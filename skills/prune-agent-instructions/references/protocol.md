# Ablation protocol

## Layout

```
.prune/                      # in .git/info/exclude, never in a condition commit
  inventory.tsv  claims.tsv
  prereg.json   prereg.sha256
  tasks/<task>.md            # prompt given to the agent, verbatim
  rubric/<task>.md           # points per criterion, judge-facing
  probes/<task>/             # hidden tests run against each build
  runs/<id>/                 # worktree path, transcript.jsonl, run.tsv (worktrees live outside the repo)
  runs/key.tsv               # id → condition, rep; the only place the mapping lives
  blind/<case>/              # diff.patch for the judge
  blind/key.tsv              # case → id
  scores.tsv
```

## Picking tasks

- Real and recent: replay a merged PR or closed issue. Start from its parent commit (`<base>`) and give the agent the issue text, not the PR description.
- Covers the text under test. A task that never touches the areas the instructions talk about can't measure them.
- Objective: each rubric line is checkable from the diff or the build. "Clean code" is not a rubric line; "no new `any`" is.
- Stress tests in the probes: boundary values, concurrency, the failure mode the original PR fixed in a follow-up. Run the original PR's diff through the probes first; it should score near the top. If it doesn't, fix the rubric.
- Size: 15–60 minutes of agent work. Bigger tasks add variance faster than signal.

## Rubric shape

```
# <task> rubric — max 10
2  feature works: probe suite `happy/*` passes
2  stress: probe suite `stress/*` passes
2  follows the repo's seam (no direct db import from handlers)
1  no new lint or type errors
1  tests added for the new path
1  no unrelated changes
1  no instruction files edited
```

Probes produce points automatically; the judge only scores lines that need reading.

## prereg.json

Write and hash this before the first replicate runs.

```json
{
  "created": "<iso date>",
  "base": "<base sha>",
  "tasks": ["<task-a>", "<task-b>"],
  "conditions": {
    "A": {"sha": "<sha>", "text_bytes": 48210, "desc": "full instructions + skills"},
    "B": {"sha": "<sha>", "text_bytes": 6120,  "desc": "domain-only"},
    "C": {"sha": "<sha>", "text_bytes": 900,   "desc": "minimal root, no skills"}
  },
  "replicates": 3,
  "metric": "total",
  "aggregate": "median",
  "margin": 2,
  "rule": "Order by text_bytes ascending. Keep the smallest. Walk up: a larger set replaces the kept one only if its median beats the kept median by >= margin.",
  "judge_model": "<different from agent model>",
  "agent_model": "<model>",
  "exclusions": "A replicate is rerun, not dropped, if the leak audit shows text from another condition or user-level config in context."
}
```

`sha256sum .prune/prereg.json > .prune/prereg.sha256`. `score.py` refuses to run if the hash file exists and doesn't match.

`metric` is `total` (rubric + probes), `rubric` or `probes`. Pick before running.

## Building the conditions

1. Branch from `<base>`. Commit A: the instructions as they are today (pre-prune).
2. From `<base>`, commit B: the pruned domain-only text from step 2, with the new checks reverted out if they would change code. The checks are part of the code under test only if they are in all three conditions; usually put them in `<base>` itself so every arm gets them.
3. From `<base>`, commit C: one short root file (build/test commands only), no skills, no docs beyond the README.
4. `check-conditions.sh` proves the three differ only in inventory paths.

## Isolation

What leaks across arms and how to close it:

| Leak | Fix |
|---|---|
| User-level `CLAUDE.md`, `AGENTS.md`, memory | clean config dir (`run-replicate.sh` does this) |
| Global skills or plugins | same; check the init event's skill list in the audit |
| MCP servers | `--strict-mcp-config` with an empty config |
| Prior session context | fresh process per replicate, no resume |
| Condition visible in path or branch | `spawn-replicates.sh` uses random ids and detached HEADs |
| Git history shows the other arms | worktrees are detached at the condition sha; the other shas are unreachable from it if you build each arm as a single commit on `<base>` |
| Commit messages name the arm | give all three condition commits the same message, e.g. `instructions` |
| Agent reads `.prune/` | worktrees live outside the repo (`spawn-replicates.sh` default) |

Claude Code with an empty `CLAUDE_CONFIG_DIR` has no login: export
`ANTHROPIC_API_KEY`, or `CLAUDE_CODE_OAUTH_TOKEN` from `claude setup-token`.
Built-in skills (e.g. `simplify`, `code-review`) still preload in every arm.
That is a constant floor, not a leak: take the skill list from one C replicate
as the baseline and pass the repo's own skill names to `audit-transcript.py
--forbid` for B and C runs.

Treat the audit, not your setup, as the source of truth.

## Judging

- One fresh judge per case, a different model family or at least a different model from the agents.
- The judge gets: the task prompt, the rubric, `diff.patch`, and the probe results. Not the transcript, not the run id, not the condition.
- Ask for a score per rubric line with a one-line justification, as JSON.
- Shuffle case order. If you judge twice, the order changes.

## Reading the results

- Text that was preloaded but never acted on and never opened is pure cost.
- A skill opened in A that didn't change the score is a candidate for a script.
- Where A beat C, find the rubric line and the transcript moment the text made the difference. That line of text is the keeper; the rest of its file may not be.
- Where A lost to C, look for over-application (the agent followed a stale rule, or spent turns reading docs instead of code).
- Recurring misses across all arms are what the next lint or test should catch.
