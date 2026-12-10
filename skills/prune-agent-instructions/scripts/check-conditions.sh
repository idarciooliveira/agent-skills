#!/usr/bin/env bash
# Prove condition commits differ from each other and from base only in instruction text.
set -euo pipefail
usage() { echo "usage: check-conditions.sh --base <sha> --inventory <inventory.tsv> NAME=<sha> NAME=<sha> ..."; }
base= inv=; conds=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --base) base=$2; shift 2;;
    --inventory) inv=$2; shift 2;;
    -h|--help) usage; exit 0;;
    *=*) conds+=("$1"); shift;;
    *) usage; exit 2;;
  esac
done
[[ -n "$base" && -n "$inv" && ${#conds[@]} -ge 2 ]] || { usage; exit 2; }

# Allowed: any path in the inventory, plus any path the inventory patterns would match
# (new or deleted instruction files won't be in an inventory taken from one side).
allowed=$(mktemp); trap 'rm -f "$allowed"' EXIT
awk -F'\t' 'NR>1 && $4 !~ /^TOTAL/ {print $4}' "$inv" >"$allowed"
is_text() {
  grep -qxF -- "$1" "$allowed" && return 0
  printf '%s\n' "$1" | grep -qE -i '(^|/)(AGENTS|CLAUDE|GEMINI)(\.[a-z]+)?\.md$|(^|/)\.(cursorrules|windsurfrules|clinerules)$|(^|/)\.(cursor|claude|agents|codex|opencode|windsurf)/|\.mdc$|(^|/)SKILL\.md$|(^|/)\.github/(copilot-instructions\.md|instructions/|prompts/)|(^|/)(docs?|design|architecture|spec|specs|adr|adrs|rfcs?)/.*\.(md|mdx|txt)$'
}

fail=0; names=(BASE); shas=("$base")
for c in "${conds[@]}"; do names+=("${c%%=*}"); shas+=("$(git rev-parse --verify "${c#*=}^{commit}")"); done

for ((i=0; i<${#shas[@]}; i++)); do
  for ((j=i+1; j<${#shas[@]}; j++)); do
    bad=()
    while IFS= read -r p; do is_text "$p" || bad+=("$p"); done < <(git diff --name-only "${shas[i]}" "${shas[j]}")
    if [[ ${#bad[@]} -gt 0 ]]; then
      fail=1; echo "FAIL ${names[i]} vs ${names[j]}: non-instruction paths differ:"; printf '  %s\n' "${bad[@]}"
    else
      n=$(git diff --name-only "${shas[i]}" "${shas[j]}" | wc -l)
      echo "ok   ${names[i]} vs ${names[j]}: $n instruction file(s) differ, no code"
    fi
  done
done
for ((i=1; i<${#shas[@]}; i++)); do
  git merge-base --is-ancestor "$base" "${shas[i]}" || { fail=1; echo "FAIL ${names[i]} is not based on $base"; }
done
exit $fail
