# homelab

Host configuration files, maintenance scripts, and architectural decisions for the homelab workstation.

## Setup

Enable the repository's Conventional Commits hook and message template once per clone:

```bash
git config --local core.hooksPath .githooks
git config --local commit.template .gitmessage
```

## Conventions

* **Commit messages:** [Conventional Commits v1.0.0](https://www.conventionalcommits.org/en/v1.0.0/) — see [CONTRIBUTING.md](CONTRIBUTING.md)
* **Architectural decisions:** [MADR 4.0.0](https://adr.github.io/madr/) — see [docs/decisions/](docs/decisions/)
