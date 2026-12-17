#!/usr/bin/env bash
# Tracks which tmux session each Ghostty terminal is attached to, so
# `tmux-rehydrate` (~/bin) can reattach Ghostty's restored windows after a
# reboot. Ghostty saves each terminal's UUID with its window state and restores
# the same UUID, but restored terminals get new ttys, so the map is keyed by
# UUID and carries the current tty for the detach check.
#
# Map format, one line per Ghostty terminal: <uuid>\t<tty>\t<session>
#
# Subcommands:
#   record       client-attached / client-session-changed hook
#   detach TTY   client-detached hook; TTY comes from #{hook_client}, since
#                #{client_tty} is empty once the client has detached
#   restored     @resurrect-hook-post-restore-all; marks a finished restore
#   terminals    print <uuid>\t<tty> for every live Ghostty terminal

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/tmux-ghostty"
MAP="$STATE_DIR/map"
LOCK="$STATE_DIR/map.lock"
RESTORED="$STATE_DIR/restored"
LOG="$STATE_DIR/map.log"

# Seconds to wait before judging a detach. Closing a Ghostty window hangs up
# its shell and the tty device disappears; a manual detach leaves the shell.
DETACH_GRACE=3

mkdir -p "$STATE_DIR"

# Sending AppleScript to Ghostty launches it if it isn't running, which could
# reopen Ghostty during logout. pgrep and `is running` both guard against that.
terminals() {
  pgrep -xq ghostty || return 1
  osascript <<'EOF'
if application "Ghostty" is running then
  -- inside the tell block, `tab` means Ghostty's tab class
  set sep to character id 9
  set out to ""
  with timeout of 5 seconds
    tell application "Ghostty"
      repeat with s in (every terminal)
        set out to out & (id of s) & sep & (tty of s) & linefeed
      end repeat
    end tell
  end timeout
  return out
end if
error "Ghostty is not running"
EOF
}

# Same symlink lock as resurrect-save-locked.sh, except it waits: hooks fire
# together when tmux-rehydrate attaches several windows, and every write must land.
lock() {
  local tries=50 holder
  until ln -s "$$" "$LOCK" 2>/dev/null; do
    holder=$(readlink "$LOCK")
    if [ -n "$holder" ] && ! kill -0 "$holder" 2>/dev/null; then
      rm -f "$LOCK"
      continue
    fi
    (( --tries > 0 )) || return 1
    sleep 0.1
  done
  trap 'rm -f "$LOCK"' EXIT
}

# Rewrite the map from the live Ghostty terminals: drop terminals Ghostty no
# longer has, refresh every tty, and set the session for each attached one.
# Live terminals that aren't attached keep their entry, which covers restored
# windows that tmux-rehydrate hasn't reattached yet.
record() {
  local live clients
  pgrep -xq ghostty || return 0
  # Ghostty older than 1.4.0 has no tty property, so this fails on every call.
  # Exit 0 regardless: tmux shows a message in the pane when a hook fails.
  if ! live=$(terminals 2>&1); then
    printf '%s record: cannot list Ghostty terminals (needs Ghostty 1.4.0+): %s\n' \
      "$(date '+%Y-%m-%d %H:%M:%S')" "$live" >> "$LOG"
    return 0
  fi
  clients=$(tmux list-clients -F '#{client_tty}	#{session_name}') || return 0
  lock || return 1
  touch "$MAP"
  LIVE="$live" CLIENTS="$clients" awk -F'\t' -v OFS='\t' '
    BEGIN {
      n = split(ENVIRON["LIVE"], rows, "\n")
      for (i = 1; i <= n; i++) if (split(rows[i], f, "\t") == 2) tty_of[f[1]] = f[2]
      n = split(ENVIRON["CLIENTS"], rows, "\n")
      for (i = 1; i <= n; i++) if (split(rows[i], f, "\t") == 2) session_on[f[1]] = f[2]
    }
    $1 in tty_of { session[$1] = $3 }
    END {
      for (uuid in tty_of) {
        tty = tty_of[uuid]
        if (tty in session_on) session[uuid] = session_on[tty]
        if (uuid in session) print uuid, tty, session[uuid]
      }
    }' "$MAP" > "$MAP.tmp" && mv "$MAP.tmp" "$MAP"
}

detach() {
  local tty=$1
  [[ $tty == /dev/tty* ]] || return 0
  sleep "$DETACH_GRACE"
  # The window attached again during the grace period, e.g. `tat other`.
  tmux list-clients -F '#{client_tty}' 2>/dev/null | grep -qxF "$tty" && return 0
  # Nothing left on the tty: the window closed (Cmd-W, quit, reboot). Keep the
  # entry so a restored window reattaches; record prunes it if the window is gone.
  [ -n "$(ps -t "$tty" -o pid= 2>/dev/null)" ] || return 0
  lock || return 1
  [ -f "$MAP" ] || return 0
  awk -F'\t' -v tty="$tty" '$2 != tty' "$MAP" > "$MAP.tmp" && mv "$MAP.tmp" "$MAP"
}

case "${1:-}" in
  record) record ;;
  detach) detach "${2:-}" ;;
  restored) touch "$RESTORED" ;;
  terminals) terminals ;;
  *)
    echo "usage: ${0##*/} record | detach TTY | restored | terminals" >&2
    exit 2
    ;;
esac
