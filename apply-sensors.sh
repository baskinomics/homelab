#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SENSORS_SRC="${SCRIPT_DIR}/config/tuf-b650.conf"
SENSORS_DST=/etc/sensors.d/tuf-b650.conf
MODPROBE_CONF=/etc/modprobe.d/nct6775.conf
MODULES_LOAD_CONF=/etc/modules-load.d/nct6775.conf

if [[ ! -f "$SENSORS_SRC" ]]; then
    echo "ERROR: Sensor config not found: $SENSORS_SRC" >&2
    exit 1
fi

# Use sudo only when the script is not already running as root.
SUDO=()
if (( EUID != 0 )); then
    SUDO=(sudo)
fi

"${SUDO[@]}" mkdir -p /etc/modprobe.d /etc/modules-load.d /etc/sensors.d

"${SUDO[@]}" tee "$MODPROBE_CONF" >/dev/null <<'EOF'
# Force-bind Nuvoton NCT6799D-R on ASUS TUF GAMING B650-PLUS WIFI as nct6796.
# See docs/decisions/0005-force-bind-nct6775-for-asus-b650-sensors.md.
options nct6775 force_id=0xd420
EOF

"${SUDO[@]}" tee "$MODULES_LOAD_CONF" >/dev/null <<'EOF'
# Load nct6775 on boot for ASUS TUF GAMING B650-PLUS WIFI Super I/O telemetry.
# See docs/decisions/0005-force-bind-nct6775-for-asus-b650-sensors.md.
nct6775
EOF

"${SUDO[@]}" install -Dm644 "$SENSORS_SRC" "$SENSORS_DST"

if grep -q '^nct6775 ' /proc/modules; then
    "${SUDO[@]}" modprobe -r nct6775
fi
"${SUDO[@]}" modprobe nct6775

echo "=== Verification ==="
grep -E '^nct6775 ' /proc/modules
sensors 'nct6796-*'
