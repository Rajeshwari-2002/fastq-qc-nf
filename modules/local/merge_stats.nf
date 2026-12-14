/*
 * Concatenate all per-sample stats into summary.tsv and add a PASS/WARN status column.
 */
process MERGE_STATS {
    conda     "conda-forge::python=3.12"
    container "python:3.12-slim"
    publishDir "${params.outdir}", mode: 'copy'

    input:
    path stats_files

    output:
    path "summary.tsv", emit: summary

    script:
    """
    printf "sample\\tread\\tnum_seqs\\tsum_len\\tmin_len\\tavg_len\\tmax_len\\tq20_pct\\tq30_pct\\tmean_quality\\tgc_pct\\tstatus\\n" > summary.tsv
    cat ${stats_files} \\
        | LC_ALL=C sort -k1,1 -k2,2 \\
        | awk -F'\\t' -v OFS='\\t' -v minr=${params.min_reads} -v minq=${params.min_quality} '
            { st = (\$3 >= minr && \$10 >= minq) ? "PASS" : "WARN"; print \$0, st }' \\
        >> summary.tsv
    """
}
