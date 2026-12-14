#!/usr/bin/env bash
# Regenerates the tiny synthetic FASTQ files in assets/test_data/ (deterministic).
# sample1, sample2: paired-end   |   sample3: single-end with deliberately low quality (-> WARN)
set -euo pipefail
OUT="$(cd "$(dirname "$0")/.." && pwd)/assets/test_data"
mkdir -p "$OUT"

# make_fastq <file> <seed> <gc_fraction> <base_quality> <n_reads> <read_len>
make_fastq() {
    awk -v seed="$2" -v gc="$3" -v bq="$4" -v n="$5" -v len="$6" 'BEGIN {
        srand(seed)
        for (r = 1; r <= n; r++) {
            seq = ""; q = ""
            for (j = 0; j < len; j++) {
                if (rand() < gc) c = (rand() < 0.5) ? "G" : "C"; else c = (rand() < 0.5) ? "A" : "T"
                seq = seq c
                q = q sprintf("%c", 33 + int(bq + rand() * 6))
            }
            printf "@read%d\n%s\n+\n%s\n", r, seq, q
        }
    }' | gzip -n > "$1"
}

make_fastq "$OUT/sample1_R1.fastq.gz" 11 0.40 30 200 40
make_fastq "$OUT/sample1_R2.fastq.gz" 12 0.40 26 200 40
make_fastq "$OUT/sample2_R1.fastq.gz" 21 0.52 32 200 40
make_fastq "$OUT/sample2_R2.fastq.gz" 22 0.52 28 200 40
make_fastq "$OUT/sample3.fastq.gz"    31 0.65 12 200 40
echo "Wrote test data to $OUT"
