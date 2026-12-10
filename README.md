# Agent Skills

Custom agent skills for our team. Each skill is a folder with a `SKILL.md` file that teaches AI coding agents how to handle specific workflows — payment integrations, deployment patterns, framework conventions, and more.

Skills follow the [Agent Skills](https://agentskills.io/) format and install via the [skills.sh](https://skills.sh) CLI.

[![skills.sh](https://skills.sh/b/idarciooliveira/agent-skills)](https://skills.sh/idarciooliveira/agent-skills)

## Quick install

```bash
# List available skills
npx skills add idarciooliveira/agent-skills --list

# Install all skills (project scope, default)
npx skills add idarciooliveira/agent-skills

# Install one skill
npx skills add idarciooliveira/agent-skills --skill ekwanza

# Install globally (available across all projects)
npx skills add idarciooliveira/agent-skills -g

# Cursor only, non-interactive
npx skills add idarciooliveira/agent-skills --skill ekwanza -a cursor -y
```

### Local development

Before pushing to GitHub, install from a local clone:

```bash
npx skills add . --skill ekwanza
npx skills add . --skill payment-adapters
```

## Available skills

| Skill | Description | Install |
|---|---|---|
| `architect` | Sketch types, signatures and module structure before code — trace what the change touches, compare two shapes, pick the one with one owner per piece of state (ported from pstack) | `npx skills add idarciooliveira/agent-skills --skill architect` |
| `council` | Convene three delegate models (Claude Opus 5.5 Medium, Kimi K3.1, Google Argon) for parallel review or feedback — collect scores, summarize findings and disagreements, iterate until satisfied, and record results in the PR description | `npx skills add idarciooliveira/agent-skills --skill council` |
| `ekwanza` | Integrate É-kwanza / pay4all / AppyPay — tickets, QR, KWiK/IBAN, webhooks, GPO charges, plus production status-mapping lessons | `npx skills add idarciooliveira/agent-skills --skill ekwanza` |
| `eli5` | Explain any topic like I'm 5 — a dead-simple HTML artifact with big pictures and few words | `npx skills add idarciooliveira/agent-skills --skill eli5` |
| `emis` | Integrate EMIS GPO — OAuth2/mTLS, WebFrame, Multicaixa Express, authorizations/captures/refunds, processor declines | `npx skills add idarciooliveira/agent-skills --skill emis` |
| `file-pr` | File a concise pull request — check for an existing PR, follow repo title conventions, lead the description with the problem, open a real (non-draft) PR | `npx skills add idarciooliveira/agent-skills --skill file-pr` |
| `improve-codebase-architecture` | Scan a codebase for deepening opportunities (shallow → deep modules), publish them as an unslopped brand-style HTML plan, then grill through the one you pick | `npx skills add idarciooliveira/agent-skills --skill improve-codebase-architecture` |
| `no-comments` | Delete code comments that don't earn their place — parallel reviewers with a bundled brief, audit of kills and keeps, fixes for named workarounds, and offers to encode `do not remove` constraints as types, tests or lint | `npx skills add idarciooliveira/agent-skills --skill no-comments` |
| `payment-adapters` | Wallet orchestration — CashIn/Withdraw ports, Pending vs Rejected routing, reconciliation, dual-rail env, clearing/escrow glossary, cutover checklist | `npx skills add idarciooliveira/agent-skills --skill payment-adapters` |
| `prune-agent-instructions` | Audit agent-facing prose (AGENTS.md, skills, rules, spec docs), turn enforceable rules into lints, types and tests, then run a pre-registered, blinded A/B/C ablation eval and delete the text that doesn't earn its context | `npx skills add idarciooliveira/agent-skills --skill prune-agent-instructions` |
| `publish-plan` | Upload a brand-style HTML plan to the Cloudflare R2 `plans` bucket with the `cf` CLI, share its public link, and list or fetch earlier plans | `npx skills add idarciooliveira/agent-skills --skill publish-plan` |
| `principle-fix-root-causes` | Debugging principle — trace each symptom to the first place the system went wrong and fix it there; a guard is a fix only when the state it handles is legitimate (ported from pstack) | `npx skills add idarciooliveira/agent-skills --skill principle-fix-root-causes` |
| `simplify` | Clean up the changed code without changing behavior — 4 parallel cleanup agents review the diff for reuse, simplification, efficiency, and altitude, then apply the fixes (ported from Claude Code's built-in `/simplify`) | `npx skills add idarciooliveira/agent-skills --skill simplify` |
| `screen-capture` | Screenshots and screen recordings from WSL2 on a Windows host — PowerShell + ffmpeg gdigrab, frame extraction for visual verification | `npx skills add idarciooliveira/agent-skills --skill screen-capture` |
| `tech-lead-style` | Write pt-AO business docs (Confluence pages, proposals, decision memos, risk registers, checklists) in a terse Tech Lead style — short sentences with numbers, tables first, named owners, labelled unknowns | `npx skills add idarciooliveira/agent-skills --skill tech-lead-style` |
| `why` | Answer "why does X work this way" from the record — commits and PR discussions, cited, with inferences labeled (ported from pstack) | `npx skills add idarciooliveira/agent-skills --skill why` |
| `unslop` | Cut AI tells from writing — scans for common AI patterns and rewrites with a human voice | `npx skills add idarciooliveira/agent-skills --skill unslop` |

## Where skills are installed

After installation, skills land in agent-specific directories. For **Cursor**:

| Scope | Flag | Path |
|---|---|---|
| Project | (default) | `.agents/skills/<skill-name>/` |
| Global | `-g` | `~/.cursor/skills/<skill-name>/` |

Confirm installation:

```bash
npx skills list
```

## Usage

Once installed, agents pick up skills automatically when the task matches the skill's description. You can also mention the skill explicitly in chat (e.g. "use the ekwanza skill to add payment webhooks").

For wallet bugs (stuck Pending, UNKNOWN vs REJECTED, clearing seeds), prefer **`payment-adapters`** together with the relevant vendor skill (`emis` or `ekwanza`).

## Adding a new skill

1. Create a folder at `skills/<skill-name>/` with a `SKILL.md` file.
2. Follow the conventions in [docs/adding-skills.md](docs/adding-skills.md).
3. Verify with `npx skills add . --list` before pushing.

## Updating installed skills

Re-run the install command or use the update command to pull the latest version:

```bash
npx skills update ekwanza
npx skills update emis
npx skills update payment-adapters
```

## Repository layout

```
agent-skills/
├── README.md
├── docs/
│   └── adding-skills.md
└── skills/
    ├── e-kwanza/          # install name: ekwanza
    │   ├── SKILL.md
    │   ├── scripts/
    │   └── references/
    ├── emis/
    │   ├── SKILL.md
    │   └── references/
    ├── payment-adapters/
    │   └── SKILL.md
    ├── screen-capture/
    │   ├── SKILL.md
    │   └── scripts/
    ├── tech-lead-style/
    │   ├── SKILL.md
    │   └── references/
    └── unslop/
        └── SKILL.md
```

New skills are added as sibling folders under `skills/`.

## Publishing

There is no separate publish step. Push this repo to GitHub and share the install command. After people install from it, the repo can appear on [skills.sh](https://skills.sh) automatically.

Repository: https://github.com/idarciooliveira/agent-skills

## Attribution

`architect`, `why` and `principle-fix-root-causes` are ported from [cursor/plugins pstack](https://github.com/cursor/plugins/tree/main/pstack) (MIT, Copyright (c) 2026 Lauren Tan). `no-comments` is adapted from the same plugin. The license text is in [licenses/pstack-MIT.txt](licenses/pstack-MIT.txt).
