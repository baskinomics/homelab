#!/bin/bash
set -euo pipefail

LOG_DIR="$HOME/.cache/homelab/logs"
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/system-update-$(date +%Y%m%d-%H%M%S).log"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"
}

count_packages() {
    local pkg_manager="$1"
    local count=0
    
    case "$pkg_manager" in
        pacman)
            count=$(grep -c "installed" "$LOG_FILE" 2>/dev/null || echo 0)
            ;;
        paru)
            count=$(grep -E "building.*\[" "$LOG_FILE" 2>/dev/null | wc -l || echo 0)
            ;;
        brew)
            count=$(grep -E "Upgrading.*" "$LOG_FILE" 2>/dev/null | wc -l || echo 0)
            ;;
    esac
    echo "$count"
}

log "=== Starting system update ==="

# Step 1: Update official packages
log "Running: sudo pacman -Syu --noconfirm"
if sudo pacman -Syu --noconfirm 2>&1 | tee -a "$LOG_FILE"; then
    log "pacman update completed"
else
    log "ERROR: pacman update failed"
    exit 1
fi

# Check for kernel update
if grep -qE "\blinux[0-9]*-[0-9].*upgrade\b|\blinux[0-9]*.*replaced\b" "$LOG_FILE" 2>/dev/null; then
    if sudo pacman -Qq | grep -q "^linux[0-9]*$"; then
        log "WARNING: Kernel may have been updated. Reboot recommended."
    fi
fi

# Step 2: Update AUR packages
log "Running: paru -Syu --devel --noconfirm"
paru_output=$(paru -Syu --devel --noconfirm 2>&1 | tee -a "$LOG_FILE")
if echo "$paru_output" | grep -qE "up to date|all packages|nothing to do" 2>/dev/null; then
    log "paru update completed (no updates)"
else
    log "paru update completed"
fi

# Step 3: Update Homebrew
log "Running: brew update"
if brew update 2>&1 | tee -a "$LOG_FILE"; then
    log "brew update completed"
else
    log "ERROR: brew update failed"
    exit 1
fi

# Step 4: Upgrade Homebrew packages
log "Running: brew upgrade"
brew_upgrade_output=$(brew upgrade 2>&1 | tee -a "$LOG_FILE")
if echo "$brew_upgrade_output" | grep -q "Upgrading [0-9]*" 2>/dev/null; then
    brew_updated=$(echo "$brew_upgrade_output" | grep -oE "Upgrading [0-9]+" | grep -oE "[0-9]+" || echo "0")
    log "brew upgrade completed ($brew_updated packages)"
else
    log "brew upgrade completed (no updates)"
fi

# Summary
log "=== Update Summary ==="
log "Log file: $LOG_FILE"
log "Update completed at $(date '+%Y-%m-%d %H:%M:%S')"
