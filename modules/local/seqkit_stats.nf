/*
 * Run `seqkit stats` on each FASTQ of a sample (R1, and R2 if paired) and emit
 * one row per file: sample, read, num_seqs, sum_len, min_len, avg_len, max_len, Q20, Q30, AvgQual, GC
 */
process SEQKIT_STATS {
    tag "$sample"
    conda     "bioconda::seqkit=2.8.2"
    container "quay.io/biocontainers/seqkit:2.8.2--h9ee0642_1"

    input:
    // stageAs keeps R1/R2 in separate folders so identical file names cannot collide
    tuple val(sample), path(reads, stageAs: 'input_?/*')

    output:
    tuple val(sample), path("${sample}.stats.tsv"), emit: stats

    script:
    """
    i=1
    for f in ${reads}; do
        seqkit stats -a -T -j ${task.cpus} "\$f" | awk -F'\\t' -v OFS='\\t' -v s="${sample}" -v r="R\$i" '
            NR == 1 { for (c = 1; c <= NF; c++) h[\$c] = c; next }
            { print s, r, \$h["num_seqs"], \$h["sum_len"], \$h["min_len"], \$h["avg_len"], \$h["max_len"], \$h["Q20(%)"], \$h["Q30(%)"], \$h["AvgQual"], \$h["GC(%)"] }'
        i=\$((i + 1))
    done > ${sample}.stats.tsv
    """
}
