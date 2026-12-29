# Contributing

This repository uses **Conventional Commits v1.0.0** for commit messages and **MADR 4.0.0** for architectural decision records.

## One-Time Setup

After cloning the repository, enable the tracked commit hook and commit message template:

```bash
git config --local core.hooksPath .githooks
git config --local commit.template .gitmessage
```

## Commit Messages (Conventional Commits v1.0.0)

All commits must follow [Conventional Commits v1.0.0](https://www.conventionalcommits.org/en/v1.0.0/):

```text
<type>[optional scope][!]: <description>

[optional body]

[optional footer(s)]
```

### Allowed Types

| Type | Purpose |
| :--- | :--- |
| `feat` | New feature or capability |
| `fix` | Bug fix |
| `build` | Build, packaging, or dependency changes |
| `chore` | Routine maintenance |
| `ci` | CI or automation changes |
| `docs` | Documentation (including ADRs) |
| `perf` | Performance improvements |
| `refactor` | Restructuring without changing behavior |
| `revert` | Reverting a previous commit |
| `style` | Formatting or whitespace only |
| `test` | Adding or updating tests |

### Scopes & Breaking Changes

* **Scopes** are optional, lowercase, and name the affected subsystem — e.g., `update`, `sysctl`, `sensors`, `network`, `llm`, `adr`.
* **Breaking changes** use `!` after the type/scope (e.g., `refactor(sysctl)!: override zram swappiness via udev`) and/or a `BREAKING CHANGE: <description>` footer.
* **Body separation:** Leave one blank line between the header and any body or footer text.
* Standard Git-generated headers (`Merge ...`, `Revert "..."`, `fixup! ...`, `squash! ...`, `amend! ...`) are allowed automatically by [`.githooks/commit-msg`](.githooks/commit-msg).

## Architecture Decision Records (MADR 4.0.0)

Significant architectural and host-configuration decisions are documented under [`docs/decisions/`](docs/decisions/) using [MADR 4.0.0](https://adr.github.io/madr/).

1. Copy [`docs/decisions/adr-template.md`](docs/decisions/adr-template.md) to `docs/decisions/NNNN-short-kebab-title.md`.
2. Fill in the YAML front matter (`status`, `date`, `decision-makers`) and relevant sections.
3. Update the index table in [`docs/decisions/README.md`](docs/decisions/README.md).
