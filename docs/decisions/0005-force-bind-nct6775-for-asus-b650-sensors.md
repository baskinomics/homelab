---
status: "proposed"
date: 2026-12-29
decision-makers: repository maintainers
---

# Force-bind nct6775 with force_id=0xd420 for ASUS TUF B650 sensors

## Context and Problem Statement

The ASUS `TUF GAMING B650-PLUS WIFI` motherboard uses a Nuvoton `NCT6799D-R` Super I/O chip for fan RPMs, board voltages, and motherboard/CPU package temperatures. Although [`config/tuf-b650.conf`](../../config/tuf-b650.conf) is deployed at `/etc/sensors.d/tuf-b650.conf` targeting `chip "nct6796-*"`, neither `/etc/modprobe.d/` nor `/etc/modules-load.d/` is configured, the in-tree `asus-ec-sensors` driver does not list this board in its DMI aliases, and `nct6775` is not auto-loaded — leaving motherboard telemetry absent from `lm-sensors`.

How should we enable reliable Super I/O sensor monitoring on boot?

## Decision Drivers

* Restore fan RPM, voltage, and motherboard temperature telemetry in `lm-sensors`
* Use only in-tree kernel modules (no DKMS or out-of-tree drivers)
* Avoid weakening ACPI resource checks via `acpi_enforce_resources=lax`
* Keep host configuration reproducible from this repository

## Considered Options

* Persist `options nct6775 force_id=0xd420` in `/etc/modprobe.d/nct6775.conf`, autoload `nct6775` via `/etc/modules-load.d/nct6775.conf`, and deploy `config/tuf-b650.conf` using [`apply-sensors.sh`](../../apply-sensors.sh)
* Rely solely on `asus-ec-sensors` or `asus_wmi` (`asus` hwmon)
* Wait for upstream kernel auto-detection without `force_id` (leave motherboard sensors unmonitored)

## Decision Outcome

Chosen option: "Persist `options nct6775 force_id=0xd420` in `/etc/modprobe.d/nct6775.conf`, autoload `nct6775` via `/etc/modules-load.d/nct6775.conf`, and deploy `config/tuf-b650.conf` using [`apply-sensors.sh`](../../apply-sensors.sh)", because it restores full Super I/O telemetry using the standard in-tree `nct6775` module and existing [`config/tuf-b650.conf`](../../config/tuf-b650.conf) without kernel cmdline workarounds or out-of-tree packages.

### Consequences

* Good, because `lm-sensors` reports fan RPMs, board voltages, and motherboard/package temperatures across reboots
* Good, because all three `/etc` files are managed reproducibly by [`apply-sensors.sh`](../../apply-sensors.sh)
* Good, because no kernel boot parameters or DKMS modules are required
* Bad, because `force_id=0xd420` reports the chip as `nct6796-*` rather than `nct6799-*` and should be revisited if a future kernel adds native `NCT6799D-R` auto-detection
* Bad, because ATX fan header labels in [`config/tuf-b650.conf`](../../config/tuf-b650.conf) are provisional (`CHA_FAN3?`) and should be verified physically or under load

### Confirmation

1. Running [`apply-sensors.sh`](../../apply-sensors.sh) writes `/etc/modprobe.d/nct6775.conf`, `/etc/modules-load.d/nct6775.conf`, and `/etc/sensors.d/tuf-b650.conf`, and loads `nct6775`.
2. `sensors 'nct6796-*'` displays board voltages, fan speeds, and temperatures.
3. After reboot, `grep '^nct6775 ' /proc/modules` confirms autoload persistence.

## Pros and Cons of the Options

### Force-bind `nct6775` with `force_id=0xd420` and autoload on boot

Configure module options in `/etc/modprobe.d/nct6775.conf` and boot loading in `/etc/modules-load.d/nct6775.conf`, matching the existing `/etc/sensors.d/tuf-b650.conf` rules.

* Good, because it works immediately with the installed `nct6775.ko.zst` driver
* Good, because `sensors` labels and scaling formulas in `config/tuf-b650.conf` already match `nct6796-*`
* Neutral, because `fan6` (`CHA_FAN3?`) still needs physical/load verification on the ATX board
* Bad, because overriding the detected chip ID requires re-checking if upstream driver support changes

### Rely solely on `asus-ec-sensors` or `asus_wmi`

Use existing ASUS drivers without `nct6775`.

* Good, because zero extra modprobe config is needed
* Bad, because `TUF GAMING B650-PLUS WIFI` is absent from `asus-ec-sensors` DMI aliases, and `asus` hwmon currently exposes no fan or board voltage channels

### Leave unmonitored / wait for upstream auto-detection

Do not force-bind `nct6775`.

* Good, because no module override is maintained
* Bad, because fan failure or abnormal board/chipset thermals remain invisible to `lm-sensors`

## More Information

* Apply script: [`apply-sensors.sh`](../../apply-sensors.sh)
* Sensor label config: [`config/tuf-b650.conf`](../../config/tuf-b650.conf)
* Driver inspected: `nct6775.ko.zst` on `7.4.0-6-cachyos` (exposes `parm: force_id`)
