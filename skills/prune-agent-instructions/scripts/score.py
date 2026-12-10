#!/usr/bin/env python3
"""Apply the pre-registered prune rule to blinded scores and print the scorecard.

scores.tsv: header row, columns `id` (run id) or `case` (blind case id), `task`,
`rubric`, `probes`. With blind case ids, pass --blind-key to map them to run ids.
"""
import argparse, csv, hashlib, json, os, statistics, sys


def read_tsv(path):
    with open(path) as f:
        return list(csv.DictReader(f, delimiter="\t"))


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--prereg", required=True)
    ap.add_argument("--key", required=True, help="runs/key.tsv (id -> condition)")
    ap.add_argument("--scores", required=True)
    ap.add_argument("--blind-key", help="blind/key.tsv (case -> id)")
    a = ap.parse_args()

    raw = open(a.prereg, "rb").read()
    sha_file = os.path.splitext(a.prereg)[0] + ".sha256"
    if os.path.exists(sha_file):
        if hashlib.sha256(raw).hexdigest() != open(sha_file).read().split()[0]:
            sys.exit(f"prereg changed after registration: {a.prereg} does not match {sha_file}")
    else:
        print(f"warn: no {sha_file}; the rule was not hashed before running", file=sys.stderr)

    pre = json.loads(raw)
    conds = pre["conditions"]
    metric, margin = pre.get("metric", "total"), float(pre.get("margin", 2))
    agg_name = pre.get("aggregate", "median")
    agg = {"median": statistics.median, "mean": statistics.mean}[agg_name]

    cond_of = {r["id"]: r["condition"] for r in read_tsv(a.key)}
    case_to_id = {r["case"]: r["id"] for r in read_tsv(a.blind_key)} if a.blind_key else {}

    per = {c: {} for c in conds}  # condition -> {run id: metric summed over tasks}
    tasks = set()
    for r in read_tsv(a.scores):
        ref = r.get("case") or r.get("id")
        rid = case_to_id.get(ref, ref)
        c = cond_of.get(rid)
        if c not in per:
            sys.exit(f"score row maps to no pre-registered condition: {r}")
        rub, prb = float(r.get("rubric") or 0), float(r.get("probes") or 0)
        per[c][rid] = per[c].get(rid, 0) + {"total": rub + prb, "rubric": rub, "probes": prb}[metric]
        tasks.add(r["task"])

    order = sorted(conds, key=lambda c: conds[c]["text_bytes"])
    want_n = pre.get("replicates", 3)
    print(f"metric={metric} aggregate={agg_name} margin={margin:g} tasks={','.join(sorted(tasks))}\n")
    print(f"{'cond':<6}{'bytes':>9}{'n':>4}{'median':>9}{'mean':>8}{'min':>7}{'max':>7}  scores")
    stat = {}
    for c in order:
        v = sorted(per[c].values())
        if not v:
            sys.exit(f"no scores for condition {c}")
        if len(v) < want_n:
            print(f"warn: {c} has {len(v)} replicates, pre-registered {want_n}", file=sys.stderr)
        stat[c] = agg(v)
        print(f"{c:<6}{conds[c]['text_bytes']:>9}{len(v):>4}{statistics.median(v):>9.1f}"
              f"{statistics.mean(v):>8.1f}{min(v):>7.1f}{max(v):>7.1f}  {' '.join(f'{x:g}' for x in v)}")

    keep = order[0]
    print(f"\nstart with smallest: {keep}")
    for c in order[1:]:
        d = stat[c] - stat[keep]
        print(f"  {c} vs {keep}: {d:+.1f} (needs >= {margin:+g}) -> {c} {'replaces' if d >= margin else 'rejected'}")
        if d >= margin:
            keep = c

    print(f"\nKEEP: {keep} ({conds[keep].get('desc', '')}, {conds[keep]['text_bytes']} bytes)")
    larger = [c for c in order if conds[c]["text_bytes"] > conds[keep]["text_bytes"]]
    if larger:
        print("DELETE text present only in: " + ", ".join(larger))


if __name__ == "__main__":
    main()
