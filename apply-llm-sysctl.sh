#!/usr/bin/env bash
set -euo pipefail

SYSCTL_CONFIG=/etc/sysctl.d/99-llm-mmap.conf
STALE_SYSCTL=/etc/sysctl.d/99-jupiter-strata.conf
UDEV_RULE=/etc/udev/rules.d/99-zram-swappiness.rules

# Use sudo only when the script is not already running as root.
SUDO=()
if (( EUID != 0 )); then
    SUDO=(sudo)
fi

"${SUDO[@]}" mkdir -p /etc/sysctl.d /etc/udev/rules.d

"${SUDO[@]}" tee "$SYSCTL_CONFIG" >/dev/null <<'EOF'
# Prefer reclaiming file cache over swapping anonymous memory for mmap'd LLM workloads.
# See docs/decisions/0002-override-zram-swappiness-for-llm-mmap.md.
vm.swappiness=10

# Use the default dentry/inode reclaim behavior.
vm.vfs_cache_pressure=100
EOF

"${SUDO[@]}" tee "$UDEV_RULE" >/dev/null <<'EOF'
# Override /usr/lib/udev/rules.d/30-zram.rules (vm.swappiness=150) after zram0 initializes.
# Keeps 30-zram.rules unmasked so its zswap disablement remains intact.
# See docs/decisions/0002-override-zram-swappiness-for-llm-mmap.md.
ACTION=="change", KERNEL=="zram0", ATTR{initstate}=="1", SYSCTL{vm.swappiness}="10"
EOF

if [[ -e "$STALE_SYSCTL" ]]; then
    "${SUDO[@]}" rm -f "$STALE_SYSCTL"
    echo "Removed stale sysctl config: $STALE_SYSCTL"
fi

"${SUDO[@]}" udevadm control --reload-rules
"${SUDO[@]}" sysctl -p "$SYSCTL_CONFIG"

echo "=== Verification ==="
sysctl vm.swappiness vm.vfs_cache_pressure
printf 'zswap.enabled = %s\n' "$(cat /sys/module/zswap/parameters/enabled)"
