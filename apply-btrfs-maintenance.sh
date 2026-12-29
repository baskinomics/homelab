#!/usr/bin/env bash
set -euo pipefail

for cmd in snapper systemctl; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "ERROR: Required command not found: $cmd" >&2
        exit 1
    fi
done

# Use sudo only when the script is not already running as root.
SUDO=()
if (( EUID != 0 )); then
    SUDO=(sudo)
fi

# Lower Snapper root retention limits while keeping qgroups disabled (QGROUP="").
# See docs/decisions/0006-tune-snapper-retention-and-enable-btrfs-scrub.md.
"${SUDO[@]}" snapper -c root set-config \
    "NUMBER_LIMIT=20" \
    "NUMBER_LIMIT_IMPORTANT=10"

"${SUDO[@]}" snapper -c root cleanup number

# Enable monthly idle Btrfs scrub on / (provided by btrfs-progs).
"${SUDO[@]}" systemctl enable --now btrfs-scrub@-.timer

echo "=== Verification ==="
"${SUDO[@]}" snapper -c root get-config | grep -E '^(NUMBER_LIMIT|NUMBER_LIMIT_IMPORTANT|NUMBER_CLEANUP|QGROUP)'
printf 'Current root snapshots: %s\n' "$("${SUDO[@]}" snapper -c root list --columns number | tail -n +3 | wc -l)"
systemctl is-enabled btrfs-scrub@-.timer
systemctl list-timers btrfs-scrub@-.timer --no-pager
