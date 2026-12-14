# Changelog

## 0.2.0
- Paired-end support: samplesheet is now `sample,fastq_1,fastq_2` (leave `fastq_2` empty for single-end)
- Replaced hand-rolled awk stats with seqkit (containers + conda environments declared per process)
- New self-contained HTML QC report (reads, mean quality, GC; PASS/WARN per file)
- New `--min_reads` / `--min_quality` thresholds
- nf-test suite (`tests/`), GitHub Actions CI (pipeline + nf-test) and tag-triggered release workflow
- `install.sh` installer for Nextflow, seqkit and nf-test; Makefile shortcuts

## 0.1.0
- Initial minimal pipeline: single-end FASTQ stats merged into a TSV
