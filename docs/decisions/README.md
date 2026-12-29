# Architectural Decision Records

This repository records architectural and operational decisions using [MADR 4.0.0](https://adr.github.io/madr/) (Markdown Architectural Decision Records).

## When to Write an ADR

Write a new ADR when a change satisfies all three criteria:

1. **Hard to reverse** — changing course later carries meaningful effort or risk.
2. **Surprising without context** — a future reader would ask "why was it done this way?".
3. **Result of a real trade-off** — genuine alternatives were considered and one was selected for specific reasons.

## How to Create a New ADR

1. Copy [adr-template.md](adr-template.md) to `NNNN-short-kebab-title.md` using the next four-digit sequential number (e.g., `0002-override-zram-swappiness-via-udev.md`).
2. Fill in the YAML front matter (`status`, `date`, `decision-makers`) and relevant sections. Remove optional sections you do not need.
3. Add a row to the index table below.
4. Commit the ADR using Conventional Commits, e.g.: `docs(adr): record decision to override zram swappiness via udev`.

## Decision Index

| ADR | Title | Status | Date |
| :--- | :--- | :--- | :--- |
| [0000](0000-use-markdown-architectural-decision-records.md) | Use Markdown Architectural Decision Records (MADR) | `accepted` | 2026-12-29 |
| [0001](0001-use-conventional-commits.md) | Use Conventional Commits v1.0.0 | `accepted` | 2026-12-29 |
| [0002](0002-override-zram-swappiness-for-llm-mmap.md) | Override zram udev swappiness for local LLM mmap workloads | `accepted` | 2026-12-29 |
| [0003](0003-detect-cachyos-kernel-updates-via-package-diff.md) | Detect CachyOS kernel updates via pacman package version diff | `accepted` | 2026-12-29 |
| [0004](0004-manage-cpu-epp-via-power-profiles-daemon.md) | Manage AMD P-State EPP and CPU boost via power-profiles-daemon | `accepted` | 2026-12-29 |
| [0005](0005-force-bind-nct6775-for-asus-b650-sensors.md) | Force-bind nct6775 with force_id=0xd420 for ASUS TUF B650 sensors | `accepted` | 2026-12-29 |
| [0006](0006-tune-snapper-retention-and-enable-btrfs-scrub.md) | Tune Snapper snapshot retention and enable monthly Btrfs scrub | `accepted` | 2026-12-29 |
