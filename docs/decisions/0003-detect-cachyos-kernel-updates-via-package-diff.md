---
status: "proposed"
date: 2026-12-29
decision-makers: repository maintainers
---

# Detect CachyOS kernel updates via pacman package version diff

## Context and Problem Statement

This host runs `linux-cachyos` (`7.3.9-2`) as its active kernel with `linux-cachyos-lts` (`6.18.68-1`) as a fallback. The older updater ([`update.sh`](../../update.sh)) tried to detect kernel upgrades using regex matching against streamed `pacman` log output, which is fragile across wording changes and unrelated packages.

The replacement script ([`update-v2.sh`](../../update-v2.sh)) improved this to a before/after `pacman -Q` snapshot diff, but hardcoded `KERNEL_PKGS=(linux linux-lts linux-zen linux-hardened)` at line 153. Neither `linux-cachyos` nor `linux-cachyos-lts` is in that list, so reboot warnings never fire after kernel upgrades on this machine.

How should `update-v2.sh` reliably detect kernel upgrades on CachyOS and Arch Linux hosts?

## Decision Drivers

* Must detect `linux-cachyos` and `linux-cachyos-lts` upgrades (and continue covering standard Arch kernels)
* Detection must be deterministic and unaffected by `pacman` output formatting or localization
* Should require zero extra packages beyond `pacman` and coreutils
* Should avoid false positives from headers, firmware, or API header packages

## Considered Options

* Expand/generalize the before/after `pacman -Q` version diff in `update-v2.sh` to include `linux-cachyos` and `linux-cachyos-lts` (or dynamically query installed kernel packages excluding headers/firmware/api-headers/nvidia modules)
* Keep the hardcoded upstream Arch `KERNEL_PKGS` list in `update-v2.sh`
* Rely on regex-grepping `pacman` stdout (as in `update.sh`)
* Use an external pacman hook or `needrestart` instead of checks inside `update-v2.sh`

## Decision Outcome

Chosen option: "Expand/generalize the before/after `pacman -Q` version diff in `update-v2.sh` to include `linux-cachyos` and `linux-cachyos-lts`", because it keeps kernel detection deterministic, self-contained, and consistent with `update-v2.sh`'s structured logging and summary reporting without introducing external dependencies.

### Consequences

* Good, because upgrades to either `linux-cachyos` or `linux-cachyos-lts` reliably trigger the reboot recommendation in the update log
* Good, because comparing `pacman -Q` versions before and after `pacman -Syu` is immune to log-format or locale changes
* Good, because zero additional packages or system hooks need to be installed or maintained
* Bad, because if another kernel flavor (e.g., `linux-cachyos-eevdf` or `linux-cachyos-bore`) is installed later, a static list must be updated unless replaced with dynamic matching of `/usr/lib/modules/*/pkgbase` or filtered `pacman -Q`

### Confirmation

1. Running `kernel_versions` in `update-v2.sh` outputs the installed versions of both `linux-cachyos` and `linux-cachyos-lts`.
2. Simulating or performing an upgrade of either package causes `KERNEL_BEFORE != KERNEL_AFTER` and logs the reboot warning.

## Pros and Cons of the Options

### Before/after `pacman -Q` diff including CachyOS kernels

Extend `KERNEL_PKGS` in `update-v2.sh` with `linux-cachyos` and `linux-cachyos-lts` (optionally moving to a dynamic kernel-package query later if more flavors are used).

* Good, because it is a minimal, transparent change that fits the existing `update-v2.sh` design
* Good, because it cannot be fooled by `linux-firmware` or `linux-api-headers` updates
* Neutral, because it still only runs when invoking `update-v2.sh` rather than raw `pacman -Syu`
* Bad, because a static list requires updating when adding a new kernel flavor

### Keep the hardcoded upstream Arch `KERNEL_PKGS` list

Leave `KERNEL_PKGS=(linux linux-lts linux-zen linux-hardened)` unchanged.

* Good, because it requires no edit
* Bad, because it silently fails to detect any kernel upgrade on this CachyOS host

### Regex-grep `pacman` stdout (as in `update.sh`)

Match `(upgrading|installed) linux(-[a-zA-Z0-9]+)?\b` in the captured log.

* Good, because it catches arbitrary `linux-*` package names without enumerating them
* Bad, because it triggers false positives on `linux-firmware`, `linux-api-headers`, and `*-headers` updates and breaks if `pacman` output formatting or locale changes

### External pacman hook or `needrestart`

Delegate reboot detection to a `/etc/pacman.d/hooks/` script or a third-party utility.

* Good, because it also catches manual `pacman -Syu` runs outside `update-v2.sh`
* Bad, because it adds host-level state and/or extra packages outside this repository's self-contained updater script

## More Information

* Current updater: [`update-v2.sh`](../../update-v2.sh) (line 153: `KERNEL_PKGS`)
* Legacy updater: [`update.sh`](../../update.sh)
* Installed kernels observed on host: `linux-cachyos 7.3.9-2`, `linux-cachyos-lts 6.18.68-1`
