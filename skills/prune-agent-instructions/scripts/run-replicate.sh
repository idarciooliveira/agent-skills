#!/usr/bin/env bash
# Run one fresh, isolated headless agent in a replicate worktree and save the transcript.
# Default agent: Claude Code with an empty config dir (no user CLAUDE.md, memory, skills,
# plugins or MCP). Override with AGENT_CMD; it runs inside the worktree, gets the prompt
# on stdin, and must print a JSONL transcript to stdout.
set -euo pipefail
if [[ $# -lt 2 || "$1" == "-h" || "$1" == "--help" ]]; then
  echo "usage: run-replicate.sh <run-meta-dir> <task-prompt-file>"
  echo "env:   ANTHROPIC_API_KEY or CLAUDE_CODE_OAUTH_TOKEN (from 'claude setup-token'); the empty config dir has no login"
  echo "       AGENT_MODEL (default: CLI default), AGENT_CMD (custom agent command, replaces claude)"
  exit 0
fi
meta=$(cd "$1" && pwd); prompt=$(cd "$(dirname "$2")" && pwd)/$(basename "$2")
wt=$(cat "$meta/worktree")
[[ -e "$meta/transcript.jsonl" ]] && { echo "refusing: $meta/transcript.jsonl exists (replicates are not resumed)"; exit 1; }

cfg=$(mktemp -d "${TMPDIR:-/tmp}/cfg.XXXXXX")
mcp="$cfg/mcp.json"; echo '{"mcpServers":{}}' >"$mcp"
start=$(date +%s)
cd "$wt"
if [[ -n "${AGENT_CMD:-}" ]]; then
  bash -c "$AGENT_CMD" <"$prompt" >"$meta/transcript.jsonl" 2>"$meta/stderr.log" || echo "agent exited $?" >>"$meta/stderr.log"
else
  [[ -n "${ANTHROPIC_API_KEY:-}${CLAUDE_CODE_OAUTH_TOKEN:-}" ]] || {
    echo "refusing: set ANTHROPIC_API_KEY or CLAUDE_CODE_OAUTH_TOKEN ('claude setup-token'); the isolated config dir has no login" >&2; exit 1; }
  CLAUDE_CONFIG_DIR="$cfg" claude -p \
    --output-format stream-json --verbose \
    --permission-mode bypassPermissions \
    --setting-sources project,local \
    --strict-mcp-config --mcp-config "$mcp" \
    --no-session-persistence \
    ${AGENT_MODEL:+--model "$AGENT_MODEL"} \
    <"$prompt" >"$meta/transcript.jsonl" 2>"$meta/stderr.log" || echo "agent exited $?" >>"$meta/stderr.log"
fi
printf 'seconds\t%s\n' "$(( $(date +%s) - start ))" >"$meta/run.tsv"
git -C "$wt" add -A && git -C "$wt" -c user.name=r -c user.email=r@r commit -qm work --allow-empty
printf 'result_sha\t%s\n' "$(git -C "$wt" rev-parse HEAD)" >>"$meta/run.tsv"
rm -rf "${cfg:?}"
echo "done: $meta"
