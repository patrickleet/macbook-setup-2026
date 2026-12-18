#!/usr/bin/env bash
set -euo pipefail

SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ "${1-}" == "--auto" ]]; then
  shift
fi

LOCK_DIR="${TMPDIR:-/tmp}/macbook-setup-update-tools.lock"

# Records the last failure that raised a notification, as two lines: the epoch
# second it was sent, then its message. A run that keeps failing the same way
# notifies again only after NOTIFY_REPEAT_SECONDS; a successful run clears it.
NOTIFY_STATE_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/macbook-setup/update-tools-last-failure"
NOTIFY_REPEAT_SECONDS=$((6 * 60 * 60))

failure_reason=""
current_step=""

export PATH="$HOME/.local/bin:$HOME/.krew/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"

run_started_at="$(date '+%Y-%m-%d %H:%M:%S %Z')"
echo "[$run_started_at] update-tools.sh starting"
echo "[$run_started_at] update-tools.sh starting" >&2

fail() {
  failure_reason="$1"
  echo "$failure_reason"
  exit 1
}

notify_failure() {
  local message="$1"
  local now last_time="" last_message=""

  command -v osascript >/dev/null 2>&1 || return 0

  now="$(date +%s)"
  if [[ -f "$NOTIFY_STATE_FILE" ]]; then
    {
      IFS= read -r last_time || true
      IFS= read -r last_message || true
    } <"$NOTIFY_STATE_FILE"
    if [[ "$last_message" == "$message" && "$last_time" =~ ^[0-9]+$ ]] &&
      ((now - last_time < NOTIFY_REPEAT_SECONDS)); then
      echo "Same failure was already notified within the last $((NOTIFY_REPEAT_SECONDS / 3600))h; not notifying again"
      return 0
    fi
  fi

  if osascript - "$message" >/dev/null 2>&1 <<'APPLESCRIPT'; then
on run argv
  display notification (item 1 of argv) with title "macbook-setup" subtitle "Tool update failed"
end run
APPLESCRIPT
    mkdir -p "$(dirname "$NOTIFY_STATE_FILE")"
    printf '%s\n%s\n' "$now" "$message" >"$NOTIFY_STATE_FILE"
    echo "Sent failure notification"
  else
    echo "Could not send failure notification"
  fi
}

finish() {
  local status=$?

  if [[ -d "$LOCK_DIR" ]]; then
    rmdir "$LOCK_DIR" || true
  fi

  case "$status" in
    0)
      rm -f "$NOTIFY_STATE_FILE" || true
      ;;
    129 | 130 | 143)
      # Interrupted (HUP, INT, TERM), e.g. `launchctl kickstart -k` replacing
      # this run with a new one. Not a failure worth a notification.
      ;;
    *)
      if [[ -z "$failure_reason" ]]; then
        failure_reason="${current_step:-update-tools.sh} failed (exit $status). See the update log."
      fi
      notify_failure "$failure_reason" || true
      ;;
  esac
}

if ! mkdir "$LOCK_DIR" 2>/dev/null; then
  echo "Another update-tools.sh run is already in progress; exiting."
  exit 0
fi
trap finish EXIT

if ! command -v mise >/dev/null 2>&1; then
  fail "mise is not installed or not on PATH"
fi

log_step() {
  current_step="$1"
  echo "==> $1"
}

run_with_prefix() {
  local prefix="$1"
  local line
  shift
  # Prefix each line in the shell rather than with sed: sed block-buffers when
  # stdout is a file, which hides progress from `tail -f` until the command ends.
  "$@" 2>&1 | while IFS= read -r line || [[ -n "$line" ]]; do
    printf '[%s] %s\n' "$prefix" "$line"
  done
  return "${PIPESTATUS[0]}"
}

sync_setup_repo() {
  local current_branch

  if [[ ! -d "$SETUP_DIR/.git" ]]; then
    fail "Setup repo is not a git checkout: $SETUP_DIR"
  fi

  current_branch="$(git -C "$SETUP_DIR" branch --show-current)"
  if [[ "$current_branch" != "main" ]]; then
    fail "Setup repo is on '$current_branch'; refusing to apply anything outside main"
  fi

  if [[ -n "$(git -C "$SETUP_DIR" status --porcelain)" ]]; then
    fail "Setup repo has local changes; refusing to pull or apply them"
  fi

  log_step "Fetching origin/main"
  run_with_prefix "git" git -C "$SETUP_DIR" fetch --prune origin main

  if ! git -C "$SETUP_DIR" merge-base --is-ancestor HEAD origin/main; then
    fail "Setup repo has local commits that are not in origin/main; refusing to apply them"
  fi

  log_step "Fast-forwarding setup repo to origin/main"
  run_with_prefix "git" git -C "$SETUP_DIR" merge --ff-only origin/main
}

prepend_mise_bin_paths() {
  local bin_path
  while IFS= read -r bin_path; do
    [[ -n "$bin_path" ]] && export PATH="$bin_path:$PATH"
  done < <(mise -C "$SETUP_DIR" bin-paths)
}

sync_setup_repo
prepend_mise_bin_paths

log_step "Installing pinned tools from $SETUP_DIR/mise.toml"
run_with_prefix "mise" mise -C "$SETUP_DIR" install --yes

log_step "Pruning unused mise installs"
run_with_prefix "mise" mise -C "$SETUP_DIR" prune --yes

log_step "Repairing Go toolchain"
run_with_prefix "go-tools" "$SETUP_DIR/scripts/repair-go-tools.sh"

log_step "Repairing codex binary"
run_with_prefix "codex" "$SETUP_DIR/scripts/repair-codex-binary.sh"

prepend_mise_bin_paths

log_step "Refreshing docker compose plugin link"
run_with_prefix "docker-compose" "$SETUP_DIR/scripts/link-docker-cli-plugins.sh"

log_step "Pinned tool apply complete"
