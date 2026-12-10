#!/usr/bin/env bash
# List agent-facing text files with size. Output TSV: bytes, lines, approx_tokens, path.
set -euo pipefail
if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  echo "usage: inventory.sh [repo-dir]   (default: current dir; tracked + untracked, honours .gitignore)"
  exit 0
fi
cd "${1:-.}"

git ls-files -co --exclude-standard | grep -E -i \
  -e '(^|/)(AGENTS|CLAUDE|GEMINI|CONVENTIONS|CONTRIBUTING)(\.[a-z]+)?\.md$' \
  -e '(^|/)\.(cursorrules|windsurfrules|clinerules)$' \
  -e '(^|/)\.cursor/rules/' \
  -e '(^|/)\.(claude|agents|codex|opencode|windsurf|clinerules|roo|continue)/.*\.(md|mdc|txt|ya?ml|json)$' \
  -e '(^|/)\.github/(copilot-instructions\.md|instructions/|prompts/|chatmodes/)' \
  -e '\.mdc$' \
  -e '(^|/)(SKILL|skill)\.md$' \
  -e '(^|/)(docs?|design|architecture|spec|specs|adr|adrs|rfcs?)/.*\.(md|mdx|txt)$' \
  -e '(^|/)(ARCHITECTURE|DESIGN|SPEC|STYLEGUIDE|STYLE)\.md$' \
  | grep -v -E '(^|/)(node_modules|vendor|\.prune)/' \
  | grep -v -E '(^|/)\.claude/settings(\.local)?\.json$' \
  | sort -u \
  | while IFS= read -r f; do
      [[ -f "$f" ]] || continue
      b=$(wc -c <"$f"); l=$(wc -l <"$f")
      printf '%s\t%s\t%s\t%s\n' "$b" "$l" "$(( (b + 3) / 4 ))" "$f"
    done \
  | sort -t$'\t' -k1,1nr \
  | awk -F'\t' 'BEGIN{print "bytes\tlines\tapprox_tokens\tpath"} {print; b+=$1; t+=$3; n++} END{printf "%d\t-\t%d\tTOTAL (%d files)\n", b, t, n}'
