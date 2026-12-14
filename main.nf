#!/usr/bin/env nextflow
/*
 * fastq-qc-nf
 * Samplesheet in -> per-file FASTQ stats (seqkit) -> merged summary.tsv -> HTML QC report.
 * Supports single-end and paired-end reads, plain or gzipped.
 */
nextflow.enable.dsl = 2

include { SEQKIT_STATS } from './modules/local/seqkit_stats'
include { MERGE_STATS  } from './modules/local/merge_stats'
include { QC_REPORT    } from './modules/local/qc_report'

def helpMessage() {
    log.info """
    fastq-qc-nf v${workflow.manifest.version}

    Usage:
      nextflow run main.nf --input samplesheet.csv [options] -profile docker

    Required:
      --input         CSV with header: sample,fastq_1,fastq_2  (fastq_2 empty for single-end)

    Optional:
      --outdir        Output directory                      [default: ${params.outdir}]
      --min_reads     Flag a file WARN below this read count [default: ${params.min_reads}]
      --min_quality   Flag a file WARN below this mean Phred [default: ${params.min_quality}]

    Profiles (-profile, comma-separated):
      test            Use the bundled tiny dataset (no --input needed)
      docker | singularity | apptainer | conda
                      Software environment. With none given, seqkit and python3 must be on PATH.
    """.stripIndent()
}

// Relative paths resolve against the launch dir first, then the pipeline dir (so the
// bundled test samplesheet also works with `nextflow run <user>/<repo> -profile test`).
def resolveFile(String p) {
    def f = file(p)
    if (!f.exists() && !p.startsWith('/') && !p.contains('://')) {
        f = file("${projectDir}/${p}")
    }
    if (!f.exists()) {
        error "FASTQ file not found: ${p}"
    }
    return f
}

workflow {
    if (params.help) {
        helpMessage()
        return
    }
    if (!params.input) {
        error "Missing --input samplesheet (run with --help for usage)"
    }

    ch_reads = channel
        .fromPath(params.input, checkIfExists: true)
        .splitCsv(header: true)
        .map { row ->
            if (!row.sample || !row.fastq_1) {
                error "Samplesheet needs 'sample' and 'fastq_1' columns. Bad row: ${row}"
            }
            if (row.sample =~ /\s/) {
                error "Sample names must not contain whitespace: '${row.sample}'"
            }
            def reads = [ resolveFile(row.fastq_1) ]
            if (row.fastq_2) {
                reads << resolveFile(row.fastq_2)
            }
            tuple(row.sample, reads)
        }
        .toList()
        .map { rows ->
            def ids = rows.collect { it[0] }
            if (ids.size() != ids.toSet().size()) {
                error "Duplicate sample names in samplesheet: ${ids.findAll { ids.count(it) > 1 }.unique()}"
            }
            rows
        }
        .flatMap { it }

    SEQKIT_STATS(ch_reads)

    MERGE_STATS(SEQKIT_STATS.out.stats.map { sample, f -> f }.collect())

    QC_REPORT(MERGE_STATS.out.summary)
}

workflow.onComplete {
    if (workflow.success && !params.help) {
        log.info "Done. Results in: ${params.outdir}  (summary.tsv, qc_report.html)"
    } else if (!workflow.success) {
        log.error "Pipeline failed: ${workflow.errorMessage ?: 'see log above'}"
    }
}
