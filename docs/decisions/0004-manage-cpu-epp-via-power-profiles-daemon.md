---
status: "proposed"
date: 2026-12-29
decision-makers: repository maintainers
---

# Manage AMD P-State EPP and CPU boost via power-profiles-daemon

## Context and Problem Statement

This workstation runs an AMD Ryzen 9 7950X3D with `amd-pstate-epp` (`active`, `prefcore=enabled`), `amd_x3d_mode=frequency`, and the COSMIC desktop with `power-profiles-daemon` (`0.30-3`). Its persisted state at `/var/lib/power-profiles-daemon/state.ini` is currently `Profile=power-saver`, which sets `energy_performance_preference=power` and per-CPU `boost=0`. This caps cores at `4.20 GHz` (`scaling_max_freq=4201000` kHz) instead of `5.76 GHz` (`amd_pstate_max_freq=5763356` kHz) and neutralizes `amd_x3d_mode=frequency`.

Separately, [`epp.sh`](../../epp.sh) in this repository defines a boot-time oneshot systemd unit (`epp-performance.service`) that writes `performance` directly into `/sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference`. Installing that unit alongside `power-profiles-daemon` creates a dual-writer conflict where desktop profile changes and boot ordering race over sysfs state.

Which component should own AMD P-State EPP and CPU boost configuration?

## Decision Drivers

* There must be a single owner for EPP and CPU boost to avoid silent overrides or race conditions
* Full `5.76 GHz` boost headroom and X3D frequency-preferred CCD scheduling should be restored
* Desktop integration with COSMIC power profile controls should continue working seamlessly
* Switching between `balanced` and `performance` should be effortless without editing systemd units

## Considered Options

* Standardize on `power-profiles-daemon` (`balanced` or `performance` profile) as the single owner, and retire [`epp.sh`](../../epp.sh)
* Install `epp-performance.service` from [`epp.sh`](../../epp.sh) alongside `power-profiles-daemon`
* Disable/mask `power-profiles-daemon` and manage `amd-pstate-epp` exclusively via custom systemd units

## Decision Outcome

Chosen option: "Standardize on `power-profiles-daemon` (`balanced` or `performance` profile) as the single owner, and retire [`epp.sh`](../../epp.sh)", because it eliminates dual-writer conflicts with COSMIC desktop integration, restores full `5.76 GHz` boost and X3D frequency scheduling immediately, and allows on-demand profile switching without fighting sysfs.

### Consequences

* Good, because switching from `power-saver` to `balanced` or `performance` restores per-CPU `boost=1` and unlocks up to `5.76 GHz`
* Good, because `power-profiles-daemon` and COSMIC Settings remain consistent with zero boot-time races
* Good, because retiring `epp.sh` removes an unapplied, non-executable script without a shebang from the repository
* Bad, because `power-profiles-daemon` does not expose per-CCD or custom EPP tuning (such as `balance_performance` with custom boost caps) without moving to a different tool

### Confirmation

After switching profiles via `powerprofilesctl set performance` (or `balanced`) or COSMIC Settings:

1. `/var/lib/power-profiles-daemon/state.ini` reflects the selected profile (not `power-saver`).
2. Per-CPU `/sys/devices/system/cpu/cpu*/cpufreq/boost` reads `1` across sampled cores.
3. `/sys/devices/system/cpu/cpu*/cpufreq/scaling_max_freq` rises to `5763356` kHz (up from `4201000` kHz).
4. `/etc/systemd/system/epp-performance.service` remains absent.

## Pros and Cons of the Options

### Standardize on `power-profiles-daemon` and retire `epp.sh`

Use `powerprofilesctl` / COSMIC Settings to select `balanced` or `performance`, and remove or archive `epp.sh`.

* Good, because it uses the desktop's existing, supported power-management daemon
* Good, because profile changes persist cleanly in `/var/lib/power-profiles-daemon/state.ini`
* Neutral, because users must still choose between `balanced` (quieter idle) and `performance` (maximum responsiveness/EPP)
* Bad, because fine-grained `amd-pstate-epp` tuning beyond the three standard profiles is not directly exposed

### Install `epp-performance.service` alongside `power-profiles-daemon`

Run `epp.sh` to write `performance` to sysfs at boot while leaving `power-profiles-daemon` enabled.

* Good, because it forces `performance` EPP at the moment the oneshot runs
* Bad, because `power-profiles-daemon` can overwrite EPP afterward (or when changing profiles in COSMIC), causing silent drift and confusing behavior
* Bad, because `epp.sh` does not address per-CPU `boost=0` set by `Profile=power-saver`

### Disable/mask `power-profiles-daemon` and use custom systemd units

Manage `energy_performance_preference` and `boost` purely through repository-managed systemd units.

* Good, because it provides total control over raw sysfs attributes
* Bad, because it breaks COSMIC power-profile UI integration and creates unnecessary custom maintenance for a standard desktop/workstation

## More Information

* Legacy script proposed for retirement: [`epp.sh`](../../epp.sh)
* Observed host state before change: `/var/lib/power-profiles-daemon/state.ini` (`Profile=power-saver`, `CpuDriver=amd_pstate`, `PlatformDriver=placeholder`)
* CPU driver details: `amd-pstate-epp` (`active`, `prefcore=enabled`), `amd_x3d_mode=frequency`
