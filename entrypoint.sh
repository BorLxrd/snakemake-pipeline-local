#!/bin/bash
# Entrypoint: run snakemake or any command passed to container
set -e

if [ $# -eq 0 ]; then
    echo "Usage: docker run --rm -v \$(pwd)/data:/data variant-calling snakemake [options]"
    echo ""
    echo "Examples:"
    echo "  snakemake --cores 2 result.tsv"
    echo "  snakemake -n     # dry run"
    echo "  snakemake --cores 4 aligned_sorted.bam"
    exit 1
fi

exec "$@"