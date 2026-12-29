---
status: "accepted"
date: 2026-12-29
decision-makers: repository maintainers
---

# Tune Snapper snapshot retention and enable monthly Btrfs scrub

## Context and Problem Statement

The primary 2 TB Samsung 990 PRO uses Btrfs (`@`, `@home`, `@root`, `@srv`, `@cache`, `@tmp`, `@log`) and shares capacity between a rolling CachyOS installation (with large CUDA, PyTorch, TensorFlow, and kernel updates) and local GGUF models (currently `78%` full, `419 GiB` free).

Snapper's `root` configuration has `QGROUP=""`, which disables space-aware `SPACE_LIMIT` (`0.5`) and `FREE_LIMIT` (`0.2`) pruning, leaving `NUMBER_LIMIT="50"` and `NUMBER_LIMIT_IMPORTANT="15"` as the only bounds on `snap-pac` pre/post snapshots. Meanwhile, `fstrim.timer` is enabled, but `btrfs-progs`'s `btrfs-scrub@-.timer` is disabled, leaving the filesystem without periodic checksum verification.

How should we bound Btrfs snapshot retention and schedule integrity verification?

## Decision Drivers

* Bound disk space pinned by superseded pre/post `pacman` snapshots
* Avoid Btrfs qgroup write-amplification and balance overhead
* Preserve practical `grub-btrfs-snapper` rollback depth for recent upgrades
* Detect silent data corruption automatically with minimal foreground I/O impact
* Keep host configuration reproducible from this repository

## Considered Options

* Lower Snapper `root` limits to `NUMBER_LIMIT=20` and `NUMBER_LIMIT_IMPORTANT=10` (keeping `QGROUP=""`), and enable `btrfs-scrub@-.timer` via [`apply-btrfs-maintenance.sh`](../../apply-btrfs-maintenance.sh)
* Enable Btrfs qgroups (`QGROUP`) so `SPACE_LIMIT=0.5` / `FREE_LIMIT=0.2` take effect
* Keep default `NUMBER_LIMIT=50` / `NUMBER_LIMIT_IMPORTANT=15` and leave `btrfs-scrub@-.timer` disabled
* Disable Snapper snapshots altogether

## Decision Outcome

Chosen option: "Lower Snapper `root` limits to `NUMBER_LIMIT=20` and `NUMBER_LIMIT_IMPORTANT=10` (keeping `QGROUP=""`), and enable `btrfs-scrub@-.timer` via [`apply-btrfs-maintenance.sh`](../../apply-btrfs-maintenance.sh)", because it keeps roughly 10 pre/post upgrade pairs plus 10 important snapshots for rollback, avoids qgroup performance overhead, adds zero-dependency monthly idle scrubbing (`Nice=19`, `IOSchedulingClass=idle`, `Persistent=true`) across `/`, and stays reproducible in Git.

### Consequences

* Good, because excess numbered snapshots are capped and pruned promptly by `snapper-cleanup.timer`
* Good, because monthly Btrfs scrubs detect silent bit-rot across data and metadata checksums with low scheduling priority
* Good, because keeping `QGROUP=""` avoids Btrfs qgroup accounting overhead on heavy writes
* Bad, because rollback history is shorter (~20 numbered / 10 important snapshots instead of 50 / 15)
* Bad, because a monthly scrub generates background NVMe reads across allocated extents (mitigated by `Nice=19` and `IOSchedulingClass=idle`)

### Confirmation

After running [`apply-btrfs-maintenance.sh`](../../apply-btrfs-maintenance.sh):

1. `sudo snapper -c root get-config` reports `NUMBER_LIMIT | 20`, `NUMBER_LIMIT_IMPORTANT | 10`, and `QGROUP |`.
2. `systemctl is-enabled btrfs-scrub@-.timer` outputs `enabled`.
3. `systemctl list-timers btrfs-scrub@-.timer` shows a scheduled monthly run.

## Pros and Cons of the Options

### Lower Snapper `NUMBER_LIMIT` + enable `btrfs-scrub@-.timer`

Tighten numeric caps with Snapper's own CLI and enable the existing `btrfs-progs` scrub timer.

* Good, because it is minimal, reversible, and uses only stock `snapper` and `systemd` tools
* Good, because no filesystem quota rescan is required
* Neutral, because numeric limits do not directly enforce a GiB ceiling if a single update replaces many gigabytes
* Bad, because fewer historical snapshots remain available in GRUB

### Enable Btrfs qgroups (`QGROUP`)

Turn on Btrfs quota groups so Snapper enforces `SPACE_LIMIT` and `FREE_LIMIT`.

* Good, because cleanup becomes directly space-aware
* Bad, because qgroups introduce measurable CPU/write overhead on Btrfs workloads and add operational complexity on snapshot deletion

### Keep defaults and leave scrub disabled

Make no changes to `/etc/snapper/configs/root` or `btrfs-scrub@-.timer`.

* Good, because it retains maximum rollback depth
* Bad, because up to 50–65 snapshots can pin large superseded CUDA/kernel extents on a `78%`-full NVMe drive with no periodic checksum verification

### Disable Snapper snapshots

Stop taking pre/post upgrade snapshots.

* Good, because snapshots consume zero additional extents
* Bad, because it forfeits fast `grub-btrfs` rollback after broken rolling-release upgrades

## More Information

* Apply script: [`apply-btrfs-maintenance.sh`](../../apply-btrfs-maintenance.sh)
* Host config: `/etc/snapper/configs/root`
* Systemd timer: `/usr/lib/systemd/system/btrfs-scrub@.timer` (from `btrfs-progs`)
