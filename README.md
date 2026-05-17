# Variant Calling Pipeline

Биоинформатический пайплайн для поиска генетических вариантов (SNP/INDEL) с использованием Snakemake.

## Использование

### Docker (рекомендуется)

```bash
# Собрать образ
docker build -t variant-calling .

# Запустить пайплайн
docker run --rm -v "$(pwd)/data":/data variant-calling \
  --ref GCF_000005845.2_ASM584v2_genomic.fna.gz \
  --gff GCF_000005845.2_ASM584v2_genomic.gff.gz \
  --reads1 amp_res_1.fastq.gz \
  --reads2 amp_res_2.fastq.gz
```

### Опциональные параметры

| Параметр | По умолчанию | Описание |
|----------|--------------|----------|
| `--ploidy` | 1 | Плоидность |
| `--qual` | нет | Минимальный QUAL для фильтрации |
| `--depth` | нет | Минимальная глубина для фильтрации |

## Конфигурация

Измените `config.yaml`:

```yaml
ref: "data/GCF_000005845.2_ASM584v2_genomic.fna.gz"
gff: "data/GCF_000005845.2_ASM584v2_genomic.gff.gz"
reads1: "data/amp_res_1.fastq.gz"
reads2: "data/amp_res_2.fastq.gz"
ploidy: 1
```

## Выходные файлы

| Файл | Описание |
|------|----------|
| `result.tsv` | Финальные варианты с аннотациями |
| `annotated.vcf` | VCF с BCSQ аннотациями |
| `aligned_sorted.bam` | Выровненные риды |
| `qc/fastp.json` | QC отчет |

## Тестирование

- **Платформа**: Linux (Ubuntu 22.04) + Docker
- **Тестовые данные**: E.coli K-12 MG1655 (GCF_000005845.2)