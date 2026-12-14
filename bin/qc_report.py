#!/usr/bin/env python3
"""Build a self-contained HTML QC report (standard library only) from summary.tsv."""
import argparse
import csv
import datetime
import html
import sys

PASS_COLOR = "#2b7bba"
WARN_COLOR = "#d9822b"


def load(path):
    with open(path, newline="") as fh:
        rows = list(csv.DictReader(fh, delimiter="\t"))
    if not rows:
        sys.exit(f"ERROR: no rows found in {path}")
    return rows


def bar_chart(title, rows, key, fmt):
    """Horizontal SVG bar chart, one bar per file, coloured by PASS/WARN status."""
    values = [float(r[key]) for r in rows]
    vmax = max(values) or 1.0
    label_w, bar_w, row_h = 150, 420, 26
    height = row_h * len(rows) + 8
    out = [f'<svg viewBox="0 0 {label_w + bar_w + 100} {height}" role="img" '
           f'aria-label="{html.escape(title)}">']
    for i, (r, v) in enumerate(zip(rows, values)):
        y = i * row_h + 4
        w = max(1.0, v / vmax * bar_w)
        color = PASS_COLOR if r["status"] == "PASS" else WARN_COLOR
        label = html.escape(f'{r["sample"]} {r["read"]}')
        out.append(f'<text x="{label_w - 8}" y="{y + 16}" text-anchor="end" class="lbl">{label}</text>')
        out.append(f'<rect x="{label_w}" y="{y + 3}" width="{w:.1f}" height="{row_h - 8}" rx="3" fill="{color}"/>')
        out.append(f'<text x="{label_w + w + 6:.1f}" y="{y + 16}" class="val">{fmt(v)}</text>')
    out.append("</svg>")
    return f"<section><h2>{html.escape(title)}</h2>{''.join(out)}</section>"


def table(rows):
    head = ["sample", "read", "num_seqs", "avg_len", "mean_quality", "q30_pct", "gc_pct", "status"]
    th = "".join(f"<th>{h}</th>" for h in head)
    body = []
    for r in rows:
        cls = "pass" if r["status"] == "PASS" else "warn"
        tds = "".join(f"<td>{html.escape(r[h])}</td>" for h in head[:-1])
        body.append(f'<tr>{tds}<td><span class="badge {cls}">{r["status"]}</span></td></tr>')
    return f"<section><h2>Per-file statistics</h2><table><tr>{th}</tr>{''.join(body)}</table></section>"


CSS = """
body{font-family:system-ui,sans-serif;max-width:860px;margin:2rem auto;padding:0 1rem;color:#222}
h1{margin-bottom:.2rem} .sub{color:#666;margin-top:0}
.cards{display:flex;gap:1rem;flex-wrap:wrap;margin:1.2rem 0}
.card{border:1px solid #ddd;border-radius:8px;padding:.7rem 1rem;min-width:130px}
.card b{display:block;font-size:1.5rem}
section{margin:1.8rem 0} svg{width:100%;height:auto}
.lbl{font-size:12px;fill:#333} .val{font-size:12px;fill:#555}
table{border-collapse:collapse;width:100%;font-size:.9rem}
th,td{border-bottom:1px solid #e3e3e3;padding:.4rem .6rem;text-align:right}
th:first-child,td:first-child,th:nth-child(2),td:nth-child(2){text-align:left}
.badge{padding:.1rem .5rem;border-radius:99px;color:#fff;font-size:.8rem}
.pass{background:@PASS@}.warn{background:@WARN@}
""".replace("@PASS@", PASS_COLOR).replace("@WARN@", WARN_COLOR)


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("summary")
    ap.add_argument("output")
    ap.add_argument("--version", default="dev")
    ap.add_argument("--min-reads", default="")
    ap.add_argument("--min-quality", default="")
    a = ap.parse_args()

    rows = load(a.summary)
    n_samples = len({r["sample"] for r in rows})
    total_reads = sum(int(r["num_seqs"]) for r in rows)
    n_warn = sum(r["status"] != "PASS" for r in rows)

    cards = [("Samples", str(n_samples)), ("FASTQ files", str(len(rows))),
             ("Total reads", f"{total_reads:,}"), ("Files with WARN", str(n_warn))]
    cards_html = "".join(f'<div class="card"><b>{v}</b>{k}</div>' for k, v in cards)

    page = f"""<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><title>fastq-qc-nf report</title>
<style>{CSS}</style></head><body>
<h1>FASTQ QC report</h1>
<p class="sub">fastq-qc-nf v{html.escape(a.version)} &middot; {datetime.date.today()} &middot;
WARN if reads &lt; {html.escape(a.min_reads)} or mean quality &lt; {html.escape(a.min_quality)}</p>
<div class="cards">{cards_html}</div>
{bar_chart("Reads per file", rows, "num_seqs", lambda v: f"{v:,.0f}")}
{bar_chart("Mean base quality (Phred)", rows, "mean_quality", lambda v: f"{v:.1f}")}
{bar_chart("GC content (%)", rows, "gc_pct", lambda v: f"{v:.1f}%")}
{table(rows)}
</body></html>"""
    with open(a.output, "w") as fh:
        fh.write(page)


if __name__ == "__main__":
    main()
