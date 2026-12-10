# Classifying claims

One row per claim: the smallest statement that can be true or false on its own.
"Use pnpm, run tests with `pnpm test`, never import from `internal/`" is three claims.

## restates → delete

The agent can get it by reading the repo, faster and more reliably than from prose.

- Directory trees, "the API lives in `src/api`".
- Lists of scripts in `package.json`, `Makefile` targets, CLI flags.
- Type shapes, function signatures, enum values, env var names that a schema already declares.
- "This project uses React/Django/Go" when the manifest says so.
- Restated framework docs ("Next.js app router uses `page.tsx`").

Test: delete it and ask whether an agent would make a different mistake. If the
answer is "only if it never opens the code", delete.

## enforceable → check, then delete

A violation is visible in code or output, so a machine can catch it.

| Claim in prose | Replacement |
|---|---|
| "Never import `db` from UI components" | import-boundary lint (`eslint-plugin-boundaries`, `import-linter`, `depguard`, ArchUnit) |
| "Always use the `Money` type for amounts" | branded/newtype `Money`; make `number` fail to typecheck at the API seam |
| "Don't use `any`" / "no `print` in prod code" | lint rule at error level |
| "Every endpoint needs auth" | test that walks the router and asserts the middleware is attached |
| "Migrations must be reversible" | CI step that runs up → down → up |
| "Use pnpm, not npm" | `packageManager` field + `only-allow` preinstall |
| "Keep functions small" | complexity/length lint with a threshold, or drop it |
| "Run tests before committing" | pre-commit or CI gate |
| "Use the logger, not `console`" | lint rule plus a logger wrapper as the only export |
| "Format with X" | formatter in CI with `--check` |

Proof the check works: introduce one violation, see it fail with a message that
names the fix, revert. A check that cannot fail is not a check.

Error messages carry the guidance the prose used to: "Import from `@app/db`
through `repo/`, not directly (see `repo/README`)" reaches the agent exactly
when it needs it, at zero standing context cost.

## judgment → candidate, keep only if concise

No check catches it, and the cost of getting it wrong is real.

- Product intent and priorities ("latency matters more than memory here").
- Why a non-obvious design exists, when the code can't say it and changing it breaks something far away.
- Where to look first for a class of bug, or which of two plausible approaches the team rejected and why.
- Operational limits the code doesn't show (rate limits of a partner API, a deploy freeze window).
- Taste calls with no clean metric (naming tone in user-facing copy).

Rewrite each as one line. If it needs a paragraph, it probably wants to be a
test with a descriptive name, or a comment beside the code it governs.

These survive only if the ablation eval says the set they belong to pays for itself.

## Red flags

- Rules that say "always" or "never" are almost always `enforceable`.
- Text that mentions a file path is often `restates` and goes stale silently.
- Long skill files where the agent only needs one command: the command is the skill. Ship a script.
