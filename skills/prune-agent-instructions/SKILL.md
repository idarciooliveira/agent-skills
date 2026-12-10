---
name: prune-agent-instructions
description: >-
  Audit every piece of agent-facing prose in a repo (AGENTS.md, CLAUDE.md,
  skills, Cursor rules, architecture and spec docs), convert what can be
  enforced into lints, types and tests, delete what restates code, then run a
  pre-registered, blinded ablation eval to prove which remaining text earns its
  context window. Use when asked to prune, audit or shrink agent instructions,
  measure whether AGENTS.md or skills help, or replace docs with executable checks.
disable-model-invocation: true
---

# Prune Agent Instructions

`inventory → classify → enforce + delete → pre-register → ablate (A/B/C × 3, blinded) → score → delete losers`

Prose is the last resort. A rule that a machine can check belongs in CI, not in
the context window. What survives has to beat a smaller text set on real tasks,
measured blind, under a rule written down before the first run.

Scripts live in `scripts/` next to this file. They use bash, git and Python 3
stdlib only. Run each with `--help` for its arguments.

## 1. Inventory

```bash
scripts/inventory.sh > .prune/inventory.tsv   # bytes, lines, ~tokens, path
```

It finds root instruction files, `.cursor/rules`, `.claude/`, `.agents/`,
`.github/copilot-instructions.md`, `*.mdc`, and Markdown under
architecture/spec/design/ADR paths. Add anything it misses by hand. `.prune/`
holds the eval's private state; add it to `.git/info/exclude`.

Split every file into atomic claims and tag each one in `.prune/claims.tsv`
(`path`, `line`, `claim`, `class`, `action`). The classes, with worked
conversions, are in [references/classify.md](references/classify.md):

| Class | Action |
|---|---|
| `restates` — derivable from code, types, config, `--help` | delete |
| `enforceable` — a lint, compiler flag, typed API, test or CI check could catch a violation | build the check, prove it fails on a violation, then delete the prose |
| `judgment` — no check can catch it, and getting it wrong costs real time | keep, one line, as a candidate for the eval |

When unsure between `enforceable` and `judgment`, try to write the check first.

## 2. Prune and enforce

Order matters: checks land before prose leaves, so no rule goes unguarded.

1. For each `enforceable` claim, add the check (custom lint rule, `tsconfig`/
   compiler strictness, a branded type or narrowed API, an architecture test
   such as import-boundary rules, a CI script). Commit a deliberate violation
   locally, watch it fail, revert.
2. Delete the claim. Delete every `restates` claim.
3. Rewrite root instructions to the `judgment` claims only, plus the commands
   an agent needs to run the checks (`make check`, `pnpm test`). Target a root
   file a human can read in under a minute.
4. Split commits by concern: one per new check, one for the deletions.

The result is condition **B** (domain-only) or the input to it. Keep the
pre-prune state as condition **A**.

## 3. Ablation eval

Read [references/protocol.md](references/protocol.md) before starting. Summary:

1. **Pick 1–2 real tasks** from the repo's history (a merged PR, a closed
   issue) that touch the areas the surviving text talks about. For each, write
   an objective rubric (points per criterion) and probe tests that run against
   the built artifact, including stress cases the original PR's tests skip.
   Hide the probes from the agents: keep them in `.prune/`, not the repo.
2. **Pre-register** in `.prune/prereg.json` before any run (template in the
   protocol). Default rule: *order conditions by text bytes; keep a larger set
   only if its median score beats the next smaller kept set by at least 2
   points.* Commit or hash the file so it can't drift.
3. **Build three clean commits** on the same base that differ only in
   instruction text:
   - **A** full current instructions and skills
   - **B** domain-only instructions
   - **C** minimal root file, no skills, no extra docs

   ```bash
   scripts/check-conditions.sh --base <base> --inventory .prune/inventory.tsv A=<sha> B=<sha> C=<sha>
   ```
   It fails if any code file differs between conditions.
4. **Run 3 fresh, isolated replicates per condition.** Isolation means no user-
   level instructions, memory, global skills or MCP servers leaking in. The
   default runner is Claude Code with an empty config dir, so it needs
   `ANTHROPIC_API_KEY` or `CLAUDE_CODE_OAUTH_TOKEN`; set `AGENT_CMD` for
   another agent.
   ```bash
   scripts/spawn-replicates.sh --out .prune/runs --reps 3 A=<sha> B=<sha> C=<sha>
   scripts/run-replicate.sh .prune/runs/<id> .prune/tasks/<task>.md   # once per id
   ```
   Worktree paths and branch names are random ids; the condition key is in
   `.prune/runs/key.tsv` only.
5. **Audit leaks** per transcript:
   ```bash
   scripts/audit-transcript.py --inventory .prune/inventory.tsv .prune/runs/<id>/transcript.jsonl
   ```
   It lists what was preloaded (memory paths, skills, MCP servers from the init
   event) and which instruction files the agent actually opened. Pass the
   repo's skill names with `--forbid` for B and C runs; it exits 1 on a leak.
   A leaky replicate is invalid: fix isolation and rerun it, don't drop it.
6. **Blind and grade.**
   ```bash
   scripts/blind.sh --base <base> --runs .prune/runs --out .prune/blind
   ```
   Each blinded case has only the code diff (instruction files excluded,
   hashes, branch names, run ids and agent notes stripped). Run the probes
   against each build, then have a **different model** from the one that did
   the tasks grade each diff against the rubric, one case per fresh judge,
   without the key. Record `id<TAB>task<TAB>rubric<TAB>probes` in
   `.prune/scores.tsv`.

## 4. Score and delete

```bash
scripts/score.py --prereg .prune/prereg.json --key .prune/runs/key.tsv --scores .prune/scores.tsv
```

It applies the pre-registered rule mechanically and prints the scorecard and
the condition to keep. Do not override it. If the result feels wrong, change
the rule for the *next* run and say so.

Then:

- Delete every file and skill in the losing sets. Files no replicate opened
  in any condition are deletion candidates even if their set won: name them.
- For each recurring failure across replicates (same rubric line missed ≥2
  times), add a lint, type or test that catches it. Not new prose.
- Report: the scorecard table, bytes before/after, never-opened files, where
  extra text hurt or helped (cite the rubric lines and transcript evidence),
  checks added, files deleted. Note the caveats: n=3 per arm is a coarse
  signal, so a 2-point margin catches big effects only.
