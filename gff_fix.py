#!/usr/bin/env python3
"""gff_fix.py – Fix GFF annotation for compatibility with bcftools csq.

Converts gene-b / cds- style entries into proper transcript/CDS features
by inserting synthetic transcript lines and adjusting parent references.

Usage:
    python3 gff_fix.py --input annotation.gff --output annotation.fixed.gff
"""

import argparse
import re

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--input', required=True)
    parser.add_argument('--output', required=True)
    args = parser.parse_args()

    ALLOWED_TYPES = {'gene', 'transcript', 'CDS'}

    with open(args.input) as gff:
        with open(args.output, 'w') as out:
            for line in gff:
                if line.startswith('#'):
                    out.write(line)
                    continue
                parts = line.strip().split('\t')
                if len(parts) < 3:
                    continue
                feature_type = parts[2]
                if feature_type not in ALLOWED_TYPES:
                    continue
                if 'ID=gene-b' in line:
                    out.write(line)
                    match = re.search(r'ID=gene-b(\d+)', line)
                    if match:
                        gene_num = match.group(1)
                        l = line.strip().split('\t')
                        l[2] = 'transcript'
                        l[-1] = f'ID=transcript-b{gene_num};Parent=gene-b{gene_num};biotype=protein_coding'
                        new_line = '\t'.join(l)
                        out.write(f"{new_line}\n")
                elif 'ID=cds-' in line:
                    match = re.search(r'ID=cds-([A-Za-z0-9._]+)', line)
                    if match:
                        line = re.sub(r'Parent=gene-b(\d+)', r'Parent=transcript-b\1', line)
                    if 'biotype=' not in line:
                        line = line.rstrip('\n') + ';biotype=protein_coding\n'
                    out.write(line)
                else:
                    out.write(line)