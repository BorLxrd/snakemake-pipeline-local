configfile: "config.yaml"

import os
import re

REF = config["ref"]
GFF = config["gff"]
R1 = config["reads1"]
R2 = config["reads2"]

QUAL_FILTER = config.get("qual_filter", "")
DEPTH_FILTER = config.get("depth_filter", "")
PLOIDY = config.get("ploidy", 1)

def get_basename(path):
    return os.path.basename(path)

def strip_gz(path):
    if path.endswith(".gz"):
        return path[:-3]
    return path

def strip_double_ext(path):
    if path.endswith(".gz"):
        return path[:-3]
    return path

def get_ref_stem():
    return os.path.splitext(os.path.basename(REF))[0]

def get_gff_stem():
    return os.path.splitext(os.path.basename(GFF))[0]

rule all:
    input:
        "result.tsv",
        "aligned_sorted.bam",
        "annotated.vcf",
        "qc/fastp.json",
        "result.filtered.vcf" if (QUAL_FILTER or DEPTH_FILTER) else [],
        "result.filtered.tsv" if (QUAL_FILTER or DEPTH_FILTER) else []

rule qc_trimming:
    input:
        r1=R1,
        r2=R2
    output:
        r1="trimmed_" + get_basename(R1),
        r2="trimmed_" + get_basename(R2),
        html="qc/fastp.html",
        json="qc/fastp.json"
    threads: 12
    shell:
        "fastp -i {input.r1} -I {input.r2} "
        "-o {output.r1} -O {output.r2} "
        "-h {output.html} -j {output.json} "
        "--thread {threads}"

rule decompress_ref:
    input:
        REF
    output:
        strip_gz(get_basename(REF))
    shell:
        "zcat {input} > {output}"

rule decompress_gff:
    input:
        GFF
    output:
        strip_gz(get_basename(GFF))
    shell:
        "zcat {input} > {output}"

rule fix_gff:
    input:
        gff=strip_gz(get_basename(GFF))
    output:
        gff_fixed=re.sub(r"\.gff(\.gz)?$", ".fixed.gff", get_basename(GFF))
    shell:
        "python3 gff_fix.py --input {input.gff} --output {output.gff_fixed}"

rule bwa_index:
    input:
        ref=strip_gz(get_basename(REF))
    output:
        expand(strip_gz(get_basename(REF)) + ".{ext}", ext=["amb", "ann", "bwt", "pac", "sa"])
    shell:
        "bwa index {input.ref}"

rule align:
    input:
        ref=strip_gz(get_basename(REF)),
        r1=rules.qc_trimming.output.r1,
        r2=rules.qc_trimming.output.r2,
        idx=rules.bwa_index.output
    output:
        "aligned_sorted.bam"
    threads: 12
    shell:
        "bwa mem -t {threads} {input.ref} {input.r1} {input.r2} | "
        "samtools sort -o {output}"

rule index_bam:
    input:
        "aligned_sorted.bam"
    output:
        "aligned_sorted.bam.bai"
    shell:
        "samtools index {input}"

rule call_variants:
    input:
        ref=strip_gz(get_basename(REF)),
        bam="aligned_sorted.bam",
        bai="aligned_sorted.bam.bai"
    output:
        "raw_variants.vcf"
    shell:
        "/tmp/bcftools-1.23.1/bin/bcftools mpileup -f {input.ref} -Ou {input.bam} | "
        "/tmp/bcftools-1.23.1/bin/bcftools call --ploidy {PLOIDY} -mv -Ov -o {output}"

rule annotate_variants:
    input:
        ref=strip_gz(get_basename(REF)),
        gff=rules.fix_gff.output.gff_fixed,
        vcf="raw_variants.vcf"
    output:
        "annotated.vcf"
    shell:
        "/tmp/bcftools-1.23.1/bin/bcftools csq -l -pm -f {input.ref} -g {input.gff} {input.vcf} -Ov -o {output}"

rule export_tsv:
    input:
        "annotated.vcf"
    output:
        "result.tsv"
    shell:
        "/tmp/bcftools-1.23.1/bin/bcftools query -f '%CHROM\\t%POS\\t%BCSQ\\n' {input} > {output}"

rule filter_variants:
    input:
        "annotated.vcf"
    output:
        vcf="result.filtered.vcf",
        tsv="result.filtered.tsv"
    run:
        import subprocess
        filters = []
        if QUAL_FILTER:
            filters.append(f"QUAL>{QUAL_FILTER}")
        if DEPTH_FILTER:
            filters.append(f"DP>{DEPTH_FILTER}")
        filter_expr = " && ".join(filters) if filters else "DP>0"
        subprocess.run(f"/tmp/bcftools-1.23.1/bin/bcftools view -i '{filter_expr}' -Ov -o {output.vcf} {input}", shell=True)
        subprocess.run(f"/tmp/bcftools-1.23.1/bin/bcftools query -f '%CHROM\\t%POS\\t%BCSQ\\n' {output.vcf} > {output.tsv}", shell=True)