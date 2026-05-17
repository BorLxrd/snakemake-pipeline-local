# Snakemake Variant Calling Pipeline - Local Version

Биоинформатический пайплайн для поиска генетических вариантов (SNP/INDEL) с использованием Snakemake. Оптимизирован для **локального запуска на Linux**.

## Требования

- **Linux** (протестировано на Ubuntu 22.04)
- **Conda** (Mamba рекомендуется)
- Биоинструменты:
  - bwa >= 0.7.17
  - samtools >= 1.13
  - fastp >= 0.20.1
  - bcftools >= 1.13
  - snakemake >= 7.0
  - python3 >= 3.8

## Установка

```bash
# Клонировать репозиторий
git clone <repo_url>
cd snakemake_pipeline_local

# Создать conda окружение
conda env create -f environment.yaml
conda activate variant-calling
```

## Использование

```bash
# Запуск пайплайна
snakemake --cores 2 result.tsv
```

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

| Файл | Описание |
|------|----------|
| `result.tsv` | Финальные варианты с аннотациями |
| `annotated.vcf` | VCF с BCSQ аннотациями |
| `aligned_sorted.bam` | Выровненные риды |
| `qc/fastp.json` | QC отчет |

## Тестирование

- **Платформа**: Linux (Ubuntu 22.04)
- **Тестовые данные**: E.coli K-12 MG1655 (GCF_000005845.2)