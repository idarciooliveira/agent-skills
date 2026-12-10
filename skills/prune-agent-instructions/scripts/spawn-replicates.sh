#!/usr/bin/env bash
# Create blinded, detached worktrees: N per condition, random ids, shuffled.
# Worktrees go outside the repo so the agent can't walk up into .prune/.
set -euo pipefail
usage() { echo "usage: spawn-replicates.sh --out <meta-dir> [--reps 3] [--worktrees <dir>] NAME=<sha> ..."; }
out= reps=3 wtroot=; conds=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --out) out=$2; shift 2;;
    --reps) reps=$2; shift 2;;
    --worktrees) wtroot=$2; shift 2;;
    -h|--help) usage; exit 0;;
    *=*) conds+=("$1"); shift;;
    *) usage; exit 2;;
  esac
done
[[ -n "$out" && ${#conds[@]} -ge 1 ]] || { usage; exit 2; }
wtroot=${wtroot:-$(mktemp -d "${TMPDIR:-/tmp}/ws.XXXXXX")}
mkdir -p "$out"
[[ -e "$out/key.tsv" ]] && { echo "refusing: $out/key.tsv exists"; exit 1; }

plan=$(for c in "${conds[@]}"; do for ((r=1; r<=reps; r++)); do
  printf '%s\t%s\t%s\n' "${c%%=*}" "$(git rev-parse --verify "${c#*=}^{commit}")" "$r"; done; done | shuf)

printf 'id\tcondition\trep\tsha\tworktree\n' >"$out/key.tsv"
while IFS=$'\t' read -r name sha rep; do
  id=$(od -An -N4 -tx1 /dev/urandom | tr -d ' \n')
  wt="$wtroot/$id/repo"
  mkdir -p "$out/$id" "$wtroot/$id"
  git worktree add --detach -q "$wt" "$sha"
  printf '%s\n' "$wt" >"$out/$id/worktree"
  printf '%s\t%s\t%s\t%s\t%s\n' "$id" "$name" "$rep" "$sha" "$wt" >>"$out/key.tsv"
  echo "$id"
done <<<"$plan"
echo "key: $out/key.tsv   worktrees: $wtroot" >&2
