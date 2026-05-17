#!/usr/bin/env bash
# run_pipeline.sh – End-to-end variant calling & annotation
#
# Usage (docker run):
#   docker run --rm -v "$(pwd)/data":/data vc_pipeline \
#     --ref    reference.fna.gz \
#     --gff    annotation.gff.gz \
#     --reads1 reads_1.fastq.gz \
#     --reads2 reads_2.fastq.gz \
#     [--ploidy 1|2] [--qual 20] [--depth 10]
#
# Expected mounted /data layout:
#   /data/<ref>          – reference genome (FASTA, optionally gzipped)
#   /data/<gff>          – genome annotation (GFF, optionally gzipped)
#   /data/<reads1>       – forward reads  (FASTQ, optionally gzipped)
#   /data/<reads2>       – reverse reads  (FASTQ, optionally gzipped)
#
# Output (written to /data):
#   result.vcf            – annotated VCF
#   result.tsv            – tabular summary
#   result.filtered.vcf   – filtered annotated VCF (if --qual/--depth set)
#   result.filtered.tsv   – filtered tabular summary
#   qc/                   – FastQC & fastp reports
#   *.bam                 – sorted alignment

set -euo pipefail

# ── Parse CLI arguments ─────────────────────────────────────
REF="" ; GFF="" ; R1="" ; R2=""
PLOIDY=1 ; QUAL_FILTER="" ; DEPTH_FILTER=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --ref)    REF="$2";      shift 2 ;;
    --gff)    GFF="$2";      shift 2 ;;
    --reads1) R1="$2";       shift 2 ;;
    --reads2) R2="$2";       shift 2 ;;
    --ploidy) PLOIDY="$2";   shift 2 ;;
    --qual)   QUAL_FILTER="$2";  shift 2 ;;
    --depth)  DEPTH_FILTER="$2"; shift 2 ;;
    -h|--help)
      echo "Usage: $0 --ref REF --gff GFF --reads1 R1 --reads2 R2 [options]"
      echo "  --ref      Reference genome FASTA (may be .gz)"
      echo "  --gff      Annotation GFF (may be .gz)"
      echo "  --reads1   Forward reads FASTQ (may be .gz)"
      echo "  --reads2   Reverse reads FASTQ (may be .gz)"
      echo "  --ploidy   Ploidy for variant calling (default 1)"
      echo "  --qual     Minimum QUAL for filtering (default: none)"
      echo "  --depth    Minimum DP for filtering   (default: none)"
      exit 0
      ;;
    *) echo "Unknown argument: $1" >&2; exit 1 ;;
  esac
done

if [[ -z "$REF" || -z "$GFF" || -z "$R1" || -z "$R2" ]]; then
  echo "Error: --ref, --gff, --reads1, --reads2 are required." >&2
  exit 1
fi

# ── Helper: strip .gz extension ─────────────────────────────
base() { echo "${1%.gz}"; }

REF_NAME=$(basename "$REF")
GFF_NAME=$(basename "$GFF")
R1_NAME=$(basename "$R1")
R2_NAME=$(basename "$R2")

# ── 0. QC directory ─────────────────────────────────────────
mkdir -p /data/qc

# ── 1. Quality control & trimming ───────────────────────────
echo "=== Step 1: Quality control & trimming ==="
fastp \
  -i "/data/$R1" -I "/data/$R2" \
  -o "/data/trimmed_$(basename "$R1_NAME")" \
  -O "/data/trimmed_$(basename "$R2_NAME")" \
  -h /data/qc/fastp.html -j /data/qc/fastp.json \
  --thread "$(nproc)"

TRIMMED_R1="/data/trimmed_$(basename "$R1_NAME")"
TRIMMED_R2="/data/trimmed_$(basename "$R2_NAME")"

# ── 2. Decompress & fix reference / annotation ──────────────
echo "=== Step 2: Prepare reference & annotation ==="

REF_UNZIPPED="/data/$(basename "$(base "$REF_NAME")")"
GFF_UNZIPPED="/data/$(basename "$(base "$GFF_NAME")")"

if [[ "$REF_NAME" == *.gz ]]; then
  gunzip -kf "/data/$REF_NAME"
else
  cp "/data/$REF_NAME" "$REF_UNZIPPED"
fi

if [[ "$GFF_NAME" == *.gz ]]; then
  gunzip -kf "/data/$GFF_NAME"
else
  cp "/data/$GFF_NAME" "$GFF_UNZIPPED"
fi

GFF_FIXED="/data/$(basename "${GFF_UNZIPPED%.gff}").fixed.gff"
if [[ "${GFF_FIXED%.gff}" == "${GFF_FIXED%.fixed.gff}.fixed" ]]; then
  GFF_FIXED="${GFF_FIXED%.fixed.gff}.fixed.gff"
fi
python3 /opt/helpers/gff_fix.py --input "$GFF_UNZIPPED" --output "$GFF_FIXED"

# ── 3. Index reference genome ───────────────────────────────
echo "=== Step 3: Index reference ==="
bwa index "$REF_UNZIPPED"

# ── 4. Map reads & sort BAM ─────────────────────────────────
echo "=== Step 4: Map reads ==="
BAM="/data/aligned_sorted.bam"

bwa mem -t "$(nproc)" "$REF_UNZIPPED" "$TRIMMED_R1" "$TRIMMED_R2" \
  | samtools sort -o "$BAM"

samtools index "$BAM"

# ── 5. Call variants ────────────────────────────────────────
echo "=== Step 5: Call variants ==="
RAW_VCF="/data/raw_variants.vcf"

bcftools mpileup -f "$REF_UNZIPPED" -Ou "$BAM" \
  | bcftools call --ploidy "$PLOIDY" -mv -Ov -o "$RAW_VCF"

# ── 6. Annotate variants ────────────────────────────────────
echo "=== Step 6: Annotate variants ==="
ANN_VCF="/data/annotated.vcf"

bcftools csq -l -pm -f "$REF_UNZIPPED" -g "$GFF_FIXED" "$RAW_VCF" -Ov -o "$ANN_VCF"

# ── 7. Export to TSV ────────────────────────────────────────
echo "=== Step 7: Export to TSV ==="
RESULT_TSV="/data/result.tsv"

bcftools query -f '[%CHROM\t%POS\t%SAMPLE\t%TBCSQ\n]' "$ANN_VCF" > "$RESULT_TSV"

# ── 8. Optional filtering ───────────────────────────────────
if [[ -n "$QUAL_FILTER" || -n "$DEPTH_FILTER" ]]; then
  echo "=== Step 8: Filtering (QUAL>$QUAL_FILTER, DP>$DEPTH_FILTER) ==="

  FILTER_EXPR=""
  [[ -n "$QUAL_FILTER" ]] && FILTER_EXPR="${FILTER_EXPR}QUAL>${QUAL_FILTER}"
  [[ -n "$QUAL_FILTER" && -n "$DEPTH_FILTER" ]] && FILTER_EXPR="${FILTER_EXPR} && "
  [[ -n "$DEPTH_FILTER" ]] && FILTER_EXPR="${FILTER_EXPR}DP>${DEPTH_FILTER}"

  FILTERED_VCF="/data/result.filtered.vcf"
  FILTERED_TSV="/data/result.filtered.tsv"

  bcftools view -i "$FILTER_EXPR" -Ov -o "$FILTERED_VCF" "$ANN_VCF"
  bcftools query -f '[%CHROM\t%POS\t%SAMPLE\t%TBCSQ\n]' "$FILTERED_VCF" > "$FILTERED_TSV"
fi

# ── Done ────────────────────────────────────────────────────
echo ""
echo "=== Pipeline complete ==="
echo "  Annotated VCF : $ANN_VCF"
echo "  Result TSV    : $RESULT_TSV"
[[ -n "${QUAL_FILTER:-}" || -n "${DEPTH_FILTER:-}" ]] && echo "  Filtered VCF  : $FILTERED_VCF"
[[ -n "${QUAL_FILTER:-}" || -n "${DEPTH_FILTER:-}" ]] && echo "  Filtered TSV  : $FILTERED_TSV"
echo "  QC reports    : /data/qc/"
echo "  BAM           : $BAM"
