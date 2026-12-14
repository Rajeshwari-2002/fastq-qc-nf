# fastq-qc-nf

[![CI](https://github.com/Rajeshwari-2002/fastq-qc-nf/actions/workflows/ci.yml/badge.svg)](https://github.com/Rajeshwari-2002/fastq-qc-nf/actions/workflows/ci.yml)

A small, complete [Nextflow](https://www.nextflow.io/) pipeline: FASTQ files in, QC table and
HTML report out. Built as a learning-sized but properly structured project (modules, samplesheet,
containers, profiles, tests, CI, releases).

```
samplesheet.csv ─► SEQKIT_STATS (one task per sample, parallel) ─► MERGE_STATS ─► QC_REPORT
                                                                       │              │
                                                                  summary.tsv    qc_report.html
```

- Single-end **and** paired-end reads, `.fastq` or `.fastq.gz`
- Per file: reads, bases, length, Q20/Q30, mean quality, GC %, plus PASS/WARN status
- Reproducible: every process pins a container (Docker/Singularity/Apptainer) and a conda env
- Tested: nf-test suite + GitHub Actions CI

## 1. Install

You need **Java 17+**, **Nextflow**, and one way to get the tools: **Docker** (recommended), conda,
Singularity/Apptainer, or a local seqkit + python3.

### Option A: one command (Linux, macOS, Windows via WSL2)

```bash
git clone https://github.com/Rajeshwari-2002/fastq-qc-nf.git
cd fastq-qc-nf
./install.sh --run-test                   # installs Nextflow, then runs the test data
./install.sh --with-seqkit --run-test     # no Docker? also installs seqkit locally
./install.sh --with-nf-test               # also installs nf-test for the unit tests
```

Installs go to `~/.local/bin` (no sudo). If `nextflow` is not found afterwards:

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc && source ~/.bashrc
```

### Option B: manual

```bash
# 1. Java 17+  (check with: java -version)
sudo apt install openjdk-17-jre-headless        # Ubuntu/Debian
brew install openjdk@17                         # macOS

# 2. Nextflow
curl -s https://get.nextflow.io | bash
chmod +x nextflow && mkdir -p ~/.local/bin && mv nextflow ~/.local/bin/
nextflow -version

# 3. Pick ONE way to get seqkit/python
#    Docker: https://docs.docker.com/get-docker/   (then use -profile docker)
#    conda : https://docs.conda.io/en/latest/miniconda.html (then use -profile conda)
#    manual: ./install.sh --with-seqkit
```

> **Windows:** install [WSL2](https://learn.microsoft.com/windows/wsl/install) (Ubuntu), then
> follow the Linux steps inside it. Nextflow does not run natively on Windows.

## 2. Run the test data

```bash
nextflow run . -profile test,docker      # Docker
nextflow run . -profile test,conda       # conda (first run builds the envs)
nextflow run . -profile test             # no containers: needs seqkit + python3 on PATH
```

Then open `results_test/qc_report.html` and look at `results_test/summary.tsv`. The test set has
two paired-end samples and one single-end sample with deliberately low quality, so you will see
one `WARN`.

Run straight from GitHub without cloning:

```bash
nextflow run Rajeshwari-2002/fastq-qc-nf -profile test,docker
```

## 3. Run on your own data

Create a samplesheet (`fastq_2` left empty for single-end):

```csv
sample,fastq_1,fastq_2
liver_1,/data/liver_1_R1.fastq.gz,/data/liver_1_R2.fastq.gz
liver_2,/data/liver_2_R1.fastq.gz,/data/liver_2_R2.fastq.gz
kidney_1,/data/kidney_1.fastq.gz,
```

```bash
nextflow run . --input samplesheet.csv --outdir results -profile docker
```

Sample names must be unique and contain no spaces.

## Parameters

| Parameter       | Default   | Description                                    |
|-----------------|-----------|------------------------------------------------|
| `--input`       | none      | Samplesheet CSV (required, except `-profile test`) |
| `--outdir`      | `results` | Output directory                               |
| `--min_reads`   | `1000`    | File gets `WARN` below this read count         |
| `--min_quality` | `20`      | File gets `WARN` below this mean Phred quality |
| `--help`        |           | Print usage                                    |

Profiles: `test`, `docker`, `singularity`, `apptainer`, `conda` (combine with commas).

Handy Nextflow flags: `-resume` (reuse cached tasks), `-with-report -with-timeline -with-trace`
(execution reports), `-bg` (run in background).

## Output

```
results/
├── summary.tsv       # sample, read, num_seqs, sum_len, min_len, avg_len, max_len,
│                     # q20_pct, q30_pct, mean_quality, gc_pct, status
└── qc_report.html    # self-contained report, open in any browser
```

## 4. Develop and test

```bash
./install.sh --with-nf-test
nf-test test --profile docker      # or: nf-test test   (local seqkit + python3)
make test                          # same as: nextflow run . -profile test,docker
make clean                         # remove work/, results, caches
./scripts/make_test_data.sh        # regenerate the synthetic test FASTQs
```

CI (`.github/workflows/ci.yml`) runs the pipeline and the nf-test suite with Docker on every push
and pull request.

## 5. Publish and release

```bash
git init -b main && git add . && git commit -m "Initial commit"
git remote add origin https://github.com/Rajeshwari-2002/fastq-qc-nf.git
git push -u origin main

# release: bump `version` in nextflow.config and CHANGELOG.md, commit, then
git tag v0.2.0 && git push origin v0.2.0
```

Pushing a `v*` tag triggers `.github/workflows/release.yml`, which checks the tag matches the
manifest version and creates a GitHub Release with generated notes. Users can then pin it:

```bash
nextflow run Rajeshwari-2002/fastq-qc-nf -r v0.2.0 -profile test,docker
```

## Project layout

```
main.nf                      # samplesheet parsing + workflow wiring
nextflow.config              # params, defaults, profiles
modules/local/               # one process per file (seqkit_stats, merge_stats, qc_report)
bin/qc_report.py             # HTML report generator (stdlib only; auto-added to PATH by Nextflow)
assets/                      # test samplesheet + tiny synthetic FASTQs
tests/                       # nf-test tests and bad-input samplesheets
scripts/make_test_data.sh    # regenerates the test FASTQs
install.sh  Makefile         # setup and shortcuts
.github/workflows/           # CI + release automation
```

## Troubleshooting

| Problem | Fix |
|---|---|
| `Java not found` / wrong version | Install Java 17+, check `java -version` |
| `nextflow: command not found` | Add `~/.local/bin` to PATH (see Install) |
| `seqkit: command not found` | Use `-profile docker` or `conda`, or `./install.sh --with-seqkit` |
| Docker permission denied | Add yourself to the `docker` group (Linux) or start Docker Desktop |
| Task failed, unclear why | `cd` into the task dir shown in the error and read `.command.err`, `.command.sh` |
| Changed code, want a clean rerun | Drop `-resume` or run `make clean` |
| Behind a proxy | `export https_proxy=...` before running Nextflow |

## Ideas for extending

- Add FastQC or fastp as extra modules and merge their output
- Add MultiQC for a combined report
- Add a `conf/` folder and an institutional profile for your HPC (SLURM, SGE, ...)
- Publish to the [nf-core](https://nf-co.re/) style template once you outgrow this layout

## License

MIT

## Try it on real public data

Download four small SARS-CoV-2 FASTQ files (about 9 KB each, 100 reads) and run the pipeline on them:

```bash
mkdir -p data && cd data
base=https://raw.githubusercontent.com/nf-core/test-datasets/modules/data/genomics/sarscov2/illumina/fastq
wget $base/test_1.fastq.gz $base/test_2.fastq.gz $base/test2_1.fastq.gz $base/test2_2.fastq.gz
cd ..
printf 'sample,fastq_1,fastq_2\ncovid_a,data/test_1.fastq.gz,data/test_2.fastq.gz\ncovid_b,data/test2_1.fastq.gz,data/test2_2.fastq.gz\n' > my_samples.csv
nextflow run . --input my_samples.csv --outdir covid_results --min_reads 50
```

`--min_reads 50` is needed because these files only have 100 reads each.
