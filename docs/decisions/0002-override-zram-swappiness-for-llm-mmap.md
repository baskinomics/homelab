---
status: "proposed"
date: 2026-12-29
decision-makers: repository maintainers
---

# Override zram udev swappiness for local LLM mmap workloads

## Context and Problem Statement

Local Mixture-of-Experts (MoE) LLM inference on this workstation (for example, `NemoChonk-Nano-95B-A7B-Preview-GGUF` served via Unsloth Studio in [`opencode.json`](../../opencode.json)) spills from the RTX 4090 (24 GiB VRAM) into 64 GiB DDR5 RAM using `mmap`.

Although `/etc/sysctl.d/99-llm-mmap.conf` sets `vm.swappiness=10`, CachyOS's `/usr/lib/udev/rules.d/30-zram.rules` (line 13) fires *after* `systemd-sysctl` when `zram0` initializes and resets `vm.swappiness` to `150` on every boot. In addition, a stale `/etc/sysctl.d/99-jupiter-strata.conf` (`vm.swappiness = 1`, `vm.vfs_cache_pressure = 150`) remains on disk, and [`apply-llm-sysctl.sh`](../../apply-llm-sysctl.sh) (`vm.vfs_cache_pressure=100`) previously conflicted with the retired `vfs_cache_pressure.sh` (`vm.vfs_cache_pressure=60`).

How should we ensure `vm.swappiness=10` persists reliably across reboots and package upgrades without breaking `zswap` handling or leaving conflicting configuration files behind?

## Decision Drivers

* Hot anonymous heap and KV-cache pages should stay resident in RAM rather than being compressed into `zram0` while cold mmap'd model pages remain evictable
* Configuration must survive reboots and `cachyos-settings` package updates
* Existing `zswap` disable behavior must remain intact
* There should be a single, unambiguous source of truth for LLM sysctl tuning in `/etc/sysctl.d/` and in this repository

## Considered Options

* Add `/etc/udev/rules.d/99-zram-swappiness.rules` to set `vm.swappiness=10` after `zram0` initialization, keep `/etc/sysctl.d/99-llm-mmap.conf`, remove `/etc/sysctl.d/99-jupiter-strata.conf`, and consolidate `apply-llm-sysctl.sh` / `vfs_cache_pressure.sh`
* Mask `/usr/lib/udev/rules.d/30-zram.rules` with a symlink to `/dev/null`
* Keep the CachyOS default `vm.swappiness=150`
* Disable `zram0` swap entirely

## Decision Outcome

Chosen option: "Add `/etc/udev/rules.d/99-zram-swappiness.rules` to set `vm.swappiness=10` after `zram0` initialization, keep `/etc/sysctl.d/99-llm-mmap.conf`, remove `/etc/sysctl.d/99-jupiter-strata.conf`, and consolidate `apply-llm-sysctl.sh` / `vfs_cache_pressure.sh`", because it cleanly overrides `30-zram.rules` at the same udev layer without touching vendor files, preserves `zswap` disabling, survives package upgrades, and removes conflicting sysctl definitions.

### Consequences

* Good, because `vm.swappiness=10` actually persists across reboots and `cachyos-settings` upgrades
* Good, because `/usr/lib/udev/rules.d/30-zram.rules` stays unmasked and continues disabling `zswap` alongside the `zswap.enabled=0` kernel parameter
* Good, because consolidating `apply-llm-sysctl.sh` and `vfs_cache_pressure.sh` and removing `99-jupiter-strata.conf` eliminates drift
* Bad, because `vm.swappiness` is now configured in two cooperating layers (`99-llm-mmap.conf` and `99-zram-swappiness.rules`) that must stay in sync
* Bad, because under non-LLM desktop workloads with heavy memory pressure, the kernel will prefer dropping file cache sooner than compressing idle anonymous pages into `zram0`

### Confirmation

After applying the changes and rebooting:

1. `sysctl vm.swappiness vm.vfs_cache_pressure` reports `vm.swappiness = 10` and `vm.vfs_cache_pressure = 100`.
2. `cat /sys/module/zswap/parameters/enabled` reports `N`.
3. `/etc/sysctl.d/99-jupiter-strata.conf` no longer exists.

## Pros and Cons of the Options

### Override via `/etc/udev/rules.d/99-zram-swappiness.rules` + single sysctl file

Use a higher-priority udev rule matching `zram0` initialization (`ACTION=="change", KERNEL=="zram0", ATTR{initstate}=="1", SYSCTL{vm.swappiness}="10"`) alongside `/etc/sysctl.d/99-llm-mmap.conf`, and clean up stale files.

* Good, because `/etc/udev/rules.d/` takes precedence over `/usr/lib/udev/rules.d/` and survives package upgrades
* Good, because it preserves all other actions in `30-zram.rules`
* Neutral, because the chosen `vm.swappiness` value must be updated in both the sysctl drop-in and the udev rule if changed later
* Bad, because it is less obvious to a reader who only inspects `/etc/sysctl.d/` (mitigated by this ADR and inline comments)

### Mask `/usr/lib/udev/rules.d/30-zram.rules`

Symlink `/etc/udev/rules.d/30-zram.rules -> /dev/null`.

* Good, because `/etc/sysctl.d/99-llm-mmap.conf` becomes the sole owner of `vm.swappiness`
* Bad, because masking the vendor rule also skips its `echo N > /sys/module/zswap/parameters/enabled` action (currently covered by GRUB `zswap.enabled=0`, though coupling to boot args is weaker)
* Bad, because future upstream improvements in `30-zram.rules` would be silently ignored

### Keep CachyOS default `vm.swappiness=150`

Leave `30-zram.rules` untouched and remove the `vm.swappiness=10` override.

* Good, because zero custom udev rules are needed
* Good, because `150` is generally well tuned for desktop responsiveness with fast zstd `zram0`
* Bad, because it directly contradicts the intended local-LLM mmap tuning and can push hot heap/KV-cache pages into compressed RAM swap

### Disable `zram0` swap entirely

Remove `zram-generator` configuration so there is no swap device.

* Good, because anonymous pages can never be swapped out
* Bad, because any momentary memory spike during model loading or compilation immediately triggers the kernel OOM killer instead of having a compressed 61.9 GiB safety buffer

## More Information

* Related scripts: [`apply-llm-sysctl.sh`](../../apply-llm-sysctl.sh) (supersedes and consolidates the retired `vfs_cache_pressure.sh`)
* Active vendor rule: `/usr/lib/udev/rules.d/30-zram.rules` (line 13)
* Stale config observed on host: `/etc/sysctl.d/99-jupiter-strata.conf`
