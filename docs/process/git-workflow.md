# Git Workflow

RescueMesh uses a small, reviewable commit workflow even while the repository is early.

## Branches

- `main` is the integration branch and should stay releasable.
- Feature work should use short-lived branches named `feat/<area>-<summary>`, `fix/<area>-<summary>`, `refactor/<area>-<summary>`, or `docs/<area>-<summary>`.
- Direct commits to `main` are allowed only for explicitly approved bootstrap work while the repo is still being initialized.

## Commit Format

Use Conventional Commits:

```text
<type>(<scope>): <short imperative description>
```

Allowed types: `feat`, `fix`, `refactor`, `test`, `docs`, `style`, `perf`, `build`, `ci`, `chore`, `revert`.

## Pull Requests

Before merge:

- Keep each PR focused on one logical change.
- Run Flutter format, analyzer, tests, and architecture checks.
- Run backend lint, typecheck, and tests when backend files change.
- Do not include `.env`, keys, credentials, real incident payloads, or personal data.
- Use issue links for planned work and explain offline, security, delivery-state, or migration implications.

## Protected Main Target

When repository hosting rules are enabled, protect `main` with:

- required CI status checks,
- pull request review before merge,
- no force-push except explicit recovery or history-rewrite approval,
- secret scanning enabled by the hosting provider,
- signed commits if the project later requires them.