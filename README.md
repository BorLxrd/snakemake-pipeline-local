# Variant Calling Pipeline

Биоинформатический пайплайн для поиска генетических вариантов (SNP/INDEL).

## Структура

- **Dockerfile** - устанавливает все инструменты (bcftools 1.23.1, htslib 1.23.1, bwa, samtools, fastp, snakemake)
- **Snakefile** - описывает пайплайн
- **config.yaml** - конфигурация путей

## Запуск

### 1. Собрать Docker образ
```bash
docker build -t variant-calling .
```

### 2. Запустить пайплайн через Snakemake
```bash
docker run --rm -v "$(pwd)/data":/data variant-calling \
  snakemake --cores 2 result.tsv
```

## Команды Snakemake

| Команда | Описание |
|---------|----------|
| `snakemake --cores 2 result.tsv` | Запустить полный пайплайн |
| `snakemake -n` | Dry run (посмотреть план) |
| `snakemake -c 4 aligned_sorted.bam` | Собрать только конкретный файл |
| `snakemake --delete-all-output` | Очистить результаты |

## Конфигурация

Измените `config.yaml`:

```yaml
ref: "data/GCF_000005845.2_ASM584v2_genomic.fna.gz"
gff: "data/GCF_000005845.2_ASM584v2_genomic.gff.gz"
reads1: "data/amp_res_1.fastq.gz"
reads2: "data/amp_res_2.fastq.gz"
ploidy: 1
qual_filter: ""      # Опционально
depth_filter: ""    # Опционально
```

## Выходные файлы

```
data/
├── result.tsv              # Финальные варианты с аннотациями
├── annotated.vcf          # VCF с BCSQ аннотациями
├── aligned_sorted.bam      # Выровненные риды
├── aligned_sorted.bam.bai # Индекс BAM
├── raw_variants.vcf        # raw варианты
└── qc/
    ├── fastp.json
    └── fastp.html
```

## Требования

- Docker
- Linux (протестировано на Ubuntu 22.04)

## Тестирование

```bash
# Dry run
docker run --rm -v "$(pwd)/data":/data variant-calling snakemake -n

# Запуск
docker run --rm -v "$(pwd)/data":/data variant-calling snakemake --cores 2 result.tsv
```