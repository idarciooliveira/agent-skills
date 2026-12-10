#!/usr/bin/env bash
# Turn replicate results into judge-ready cases: code diff only, ids shuffled,
# hashes, run ids, condition names and agent notes stripped.
set -euo pipefail
usage() { echo "usage: blind.sh --base <sha> --runs <runs-dir with key.tsv> --out <blind-dir> [--inventory inventory.tsv] [--redact WORD ...]"; }
base= runs= out= inv=; redact=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --base) base=$2; shift 2;;
    --runs) runs=$2; shift 2;;
    --out) out=$2; shift 2;;
    --inventory) inv=$2; shift 2;;
    --redact) redact+=("$2"); shift 2;;
    -h|--help) usage; exit 0;;
    *) usage; exit 2;;
  esac
done
[[ -n "$base" && -n "$runs" && -n "$out" ]] || { usage; exit 2; }
[[ -e "$out/key.tsv" ]] && { echo "refusing: $out/key.tsv exists"; exit 1; }
mkdir -p "$out"

# Instruction text is excluded: judges grade code, and the text itself would unblind.
excl=(':(exclude,glob)**/AGENTS.md' ':(exclude,glob)**/CLAUDE.md' ':(exclude,glob)**/GEMINI.md'
      ':(exclude,glob)**/SKILL.md' ':(exclude,glob)**/*.mdc' ':(exclude).cursor' ':(exclude).cursorrules'
      ':(exclude).claude' ':(exclude).agents' ':(exclude).codex' ':(exclude).github/copilot-instructions.md'
      ':(exclude,glob)**/NOTES*.md' ':(exclude,glob)**/SUMMARY*.md' ':(exclude,glob)**/*.orig')
if [[ -n "$inv" ]]; then
  while IFS= read -r p; do excl+=(":(exclude)$p"); done < <(awk -F'\t' 'NR>1 && $4 !~ /^TOTAL/ {print $4}' "$inv")
fi

printf 'case\tid\n' >"$out/key.tsv"
tail -n +2 "$runs/key.tsv" | shuf | while IFS=$'\t' read -r id cond _rep _sha wt; do
  case=case-$(od -An -N3 -tx1 /dev/urandom | tr -d ' \n')
  mkdir -p "$out/$case"
  sed_args=(-E -e '/^index [0-9a-f]+\.\.[0-9a-f]+/d' -e 's/\b[0-9a-f]{7,40}\b/<hash>/g' -e "s/${id}/<run>/g")
  # Condition names of 1-2 chars (A/B/C) are skipped: redacting them would mangle code.
  for w in "$cond" "${redact[@]}"; do
    [[ ${#w} -ge 3 ]] && sed_args+=(-e "s/\b${w}\b/<redacted>/g")
  done
  # Diff the working tree against base so uncommitted work counts too.
  git -C "$wt" add -A >/dev/null 2>&1 || true
  git -C "$wt" diff --cached --no-color --no-ext-diff "$base" -- . "${excl[@]}" | sed "${sed_args[@]}" >"$out/$case/diff.patch"
  git -C "$wt" diff --cached --shortstat "$base" -- . "${excl[@]}" >"$out/$case/stat.txt"
  printf '%s\t%s\n' "$case" "$id" >>"$out/key.tsv"
  echo "$case"
done
echo "judge sees: $out/case-*/diff.patch   keep from judge: $out/key.tsv" >&2
