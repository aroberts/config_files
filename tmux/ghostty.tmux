# Record which tmux session each Ghostty terminal is attached to, so
# `tmux-rehydrate` can reattach Ghostty's restored windows after a reboot.
# See ~/.tmux/scripts/ghostty-map.sh. Fixed hook indices keep re-sourcing
# idempotent; `set-hook -a` would stack another copy on every reload.
set-hook -g 'client-attached[10]' "run-shell -b '~/.tmux/scripts/ghostty-map.sh record'"
set-hook -g 'client-session-changed[10]' "run-shell -b '~/.tmux/scripts/ghostty-map.sh record'"
set-hook -g 'client-detached[10]' "run-shell -b '~/.tmux/scripts/ghostty-map.sh detach #{hook_client}'"

# Marks a finished resurrect restore; tmux-rehydrate waits for it after boot.
set -g @resurrect-hook-post-restore-all '~/.tmux/scripts/ghostty-map.sh restored'
