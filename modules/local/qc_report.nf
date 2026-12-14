/*
 * Render summary.tsv as a single self-contained HTML report (bar charts + table).
 * Uses only the Python standard library, see bin/qc_report.py.
 */
process QC_REPORT {
    conda     "conda-forge::python=3.12"
    container "python:3.12-slim"
    publishDir "${params.outdir}", mode: 'copy'

    input:
    path summary

    output:
    path "qc_report.html", emit: report

    script:
    """
    qc_report.py ${summary} qc_report.html \\
        --version ${workflow.manifest.version} \\
        --min-reads ${params.min_reads} \\
        --min-quality ${params.min_quality}
    """
}
