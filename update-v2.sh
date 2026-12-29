#!/bin/bash
#
# update-v2.sh — homelab system updater (corrected rewrite of update.sh)
#
# Updates, in order:
#   1. Official packages  (pacman -Syu)
#   2. AUR packages       (paru, optional)
#   3. Flatpak apps       (flatpak, optional)
#   4. Homebrew formulae  (brew, optional)
#
# Every step streams its output live to a timestamped log file. Failures
# no longer abort the run (except pacman, which everything else assumes);
# instead they are counted and reported in a summary, and the script exits
# non-zero if any step failed.
#
# Changes vs. update.sh:
#   - paru/flatpak/brew failures no longer kill the script via `set -e`
#   - step output streams live (no more silent command substitution)
#   - kernel update detected by before/after version diff, not log greps
#   - brew outdated count taken from `brew outdated`, not fragile parsing
#   - flock prevents concurrent runs
#   - logs older than 14 days are pruned
#   - optional --cleanup step (orphans, paccache, unused flatpaks, brew)
#   - aggregate exit status and failed-step summary
#
# Usage: update-v2.sh [-c|--cleanup] [--no-devel] [-h|--help]

set -euo pipefail

# ---------------------------------------------------------------------------
# Options
# ---------------------------------------------------------------------------
DO_CLEANUP=false
PARU_DEVEL=true
LOG_RETENTION_DAYS=14

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Updates pacman, AUR (paru), Flatpak, and Homebrew packages.

Options:
  -c, --cleanup   Also clean up after updating:
                    - remove orphaned packages (pacman -Qtdq)
                    - prune package cache, keep last 3 versions (paccache -rk3)
                    - remove unused Flatpak runtimes (flatpak uninstall --unused)
                    - prune Homebrew cache (brew cleanup)
      --no-devel  Do not pass --devel to paru when updating AUR packages.
  -h, --help      Show this help and exit.

Logs: \$HOME/.cache/homelab/logs/ (older logs pruned after ${LOG_RETENTION_DAYS} days)
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -c|--cleanup) DO_CLEANUP=true; shift ;;
        --no-devel)   PARU_DEVEL=false; shift ;;
        -h|--help)    usage; exit 0 ;;
        *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
    esac
done

# ---------------------------------------------------------------------------
# Logging
# ---------------------------------------------------------------------------
LOG_DIR="$HOME/.cache/homelab/logs"
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/system-update-$(date +%Y%m%d-%H%M%S).log"

# Prune old logs (best effort; never fail the update over this).
find "$LOG_DIR" -name 'system-update-*.log' -type f \
    -mtime +"$LOG_RETENTION_DAYS" -delete 2>/dev/null || true

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"
}

# ---------------------------------------------------------------------------
# Concurrency lock
# ---------------------------------------------------------------------------
LOCK_FILE="$HOME/.cache/homelab/update.lock"
exec 9>"$LOCK_FILE"
if ! flock -n 9; then
    echo "ERROR: another update appears to be running (lock: $LOCK_FILE)" >&2
    exit 1
fi

# ---------------------------------------------------------------------------
# sudo setup
# ---------------------------------------------------------------------------
log "=== Starting system update ==="
log "Log file: $LOG_FILE"

log "Prompting for sudo password..."
if ! sudo -v; then
    log "ERROR: sudo authentication failed."
    exit 1
fi

# Keep the sudo session alive while long builds run. The loop also exits on
# its own if the script dies (kill -0 check), as a backstop for the trap.
# fd 9 (the update lock) is closed in the subshell so a lingering child
# (e.g. `sleep 60`) can never hold the lock open after this script exits.
while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null 9>&- &
SUDO_KEEP_ALIVE_PID=$!

cleanup() {
    # Kill the current child (e.g. `sleep 60`) first, then the loop itself.
    pkill -P "$SUDO_KEEP_ALIVE_PID" 2>/dev/null || true
    kill "$SUDO_KEEP_ALIVE_PID" 2>/dev/null || true
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# ---------------------------------------------------------------------------
# Step runner helpers
# ---------------------------------------------------------------------------
FAILED=0
FAILED_STEPS=()
LAST_STEP_STATUS=0
STEP_START_LINE=0

# run_step "description" command [args...]
# Streams the command's output to the log (live, and captured in the log).
# Sets LAST_STEP_STATUS; on failure increments FAILED and records the step.
run_step() {
    local desc=$1; shift
    STEP_START_LINE=$(wc -l < "$LOG_FILE")
    log "Running: $desc"
    local status=0
    if "$@" 2>&1 | tee -a "$LOG_FILE"; then
        status=0
    else
        status=$?
    fi
    LAST_STEP_STATUS=$status
    if (( status == 0 )); then
        log "$desc completed"
    else
        log "ERROR: $desc failed (exit code $status)"
        FAILED=$((FAILED + 1))
        FAILED_STEPS+=("$desc")
    fi
}

# step_output_has <ERE>
# True if the output of the most recent run_step matches the extended regex.
step_output_has() {
    local output
    output=$(tail -n +"$((STEP_START_LINE + 1))" "$LOG_FILE")
    [[ "$output" =~ $1 ]]
}

# ---------------------------------------------------------------------------
# Kernel detection (snapshot installed kernel versions before/after pacman)
# ---------------------------------------------------------------------------
KERNEL_PKGS=(
    linux
    linux-lts
    linux-zen
    linux-hardened
    linux-cachyos
    linux-cachyos-lts
)

kernel_versions() {
    local pkg
    for pkg in "${KERNEL_PKGS[@]}"; do
        pacman -Q "$pkg" 2>/dev/null || true
    done | sort
}

# ---------------------------------------------------------------------------
# Step 1: Official packages
# ---------------------------------------------------------------------------
KERNEL_BEFORE=$(kernel_versions)

run_step "pacman -Syu" sudo pacman -Syu --noconfirm
if (( LAST_STEP_STATUS != 0 )); then
    log "ERROR: pacman update failed; aborting remaining steps."
    log "=== Update Summary ==="
    log "Completed at $(date '+%Y-%m-%d %H:%M:%S') with $FAILED failed step(s)."
    exit 1
fi

KERNEL_AFTER=$(kernel_versions)
if [ "$KERNEL_BEFORE" != "$KERNEL_AFTER" ]; then
    log "WARNING: Kernel package(s) changed. A reboot is recommended."
fi

# ---------------------------------------------------------------------------
# Step 2: AUR packages
# ---------------------------------------------------------------------------
# Build a PATH for AUR builds with system paths first and Linuxbrew excluded,
# so Homebrew toolchains (ld, nm, python3, etc.) cannot hijack makepkg builds.
aur_build_path() {
    local entry out="/usr/local/sbin:/usr/local/bin:/usr/bin"
    local IFS=':'
    for entry in $PATH; do
        case "$entry" in
            ""|/home/linuxbrew/*|"$HOME"/.linuxbrew/*|/usr/local/sbin|/usr/local/bin|/usr/bin)
                continue
                ;;
            *)
                out="${out}:${entry}"
                ;;
        esac
    done
    printf '%s\n' "$out"
}

if command -v paru >/dev/null 2>&1; then
    paru_args=(-Syu --noconfirm)
    if $PARU_DEVEL; then
        paru_args+=(--devel)
    fi
    aur_path=$(aur_build_path)
    run_step "paru ${paru_args[*]}" env PATH="$aur_path" paru "${paru_args[@]}"
    if (( LAST_STEP_STATUS == 0 )) && step_output_has "nothing to do|nothing planned|is up to date"; then
        log "AUR: already up to date"
    fi
else
    log "paru not found, skipping AUR updates."
fi

# ---------------------------------------------------------------------------
# Step 3: Flatpak apps
# ---------------------------------------------------------------------------
if command -v flatpak >/dev/null 2>&1; then
    run_step "flatpak update" flatpak update -y
    if (( LAST_STEP_STATUS == 0 )) && step_output_has "[Nn]othing to do"; then
        log "Flatpak: already up to date"
    fi
else
    log "flatpak not found, skipping Flatpak updates."
fi

# ---------------------------------------------------------------------------
# Step 4: Homebrew
# ---------------------------------------------------------------------------
if command -v brew >/dev/null 2>&1; then
    run_step "brew update" brew update

    # Count outdated formulae directly instead of parsing upgrade output.
    OUTDATED_COUNT=$(brew outdated 2>/dev/null | wc -l || true)

    # A brew hiccup shouldn't sink the rest of the run, but it's still
    # worth attempting the upgrade.
    run_step "brew upgrade" brew upgrade
    if (( LAST_STEP_STATUS == 0 )); then
        log "brew: ${OUTDATED_COUNT} package(s) were outdated before upgrade"
    fi
else
    log "brew not found, skipping Homebrew updates."
fi

# ---------------------------------------------------------------------------
# Optional cleanup
# ---------------------------------------------------------------------------
if $DO_CLEANUP; then
    log "--- Cleanup ---"

    orphan_pass=0
    prev_orphans=""
    while orphans=$(pacman -Qtdq 2>/dev/null) && [ -n "$orphans" ]; do
        if [ "$orphans" = "$prev_orphans" ]; then
            log "WARNING: Orphaned package list unchanged after removal; stopping cleanup loop."
            break
        fi
        prev_orphans="$orphans"
        orphan_pass=$((orphan_pass + 1))
        # shellcheck disable=SC2086  # intentional word splitting of package list
        run_step "remove orphaned packages (pass ${orphan_pass})" sudo pacman -Rns --noconfirm $orphans
        if (( LAST_STEP_STATUS != 0 )); then
            break
        fi
    done
    if (( orphan_pass == 0 )); then
        log "No orphaned packages to remove."
    fi

    if command -v paccache >/dev/null 2>&1; then
        run_step "paccache -rk3" sudo paccache -rk3
    else
        log "paccache not found (pacman-contrib), skipping cache pruning."
    fi

    if command -v flatpak >/dev/null 2>&1; then
        run_step "remove unused flatpaks" flatpak uninstall -y --unused
    fi

    if command -v brew >/dev/null 2>&1; then
        run_step "brew cleanup" brew cleanup
    fi
fi

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
log "=== Update Summary ==="
log "Log file: $LOG_FILE"
if (( FAILED > 0 )); then
    log "Failed step(s): ${FAILED_STEPS[*]}"
    log "Completed at $(date '+%Y-%m-%d %H:%M:%S') with $FAILED failed step(s)."
    exit 1
fi
log "All steps completed successfully at $(date '+%Y-%m-%d %H:%M:%S')."
