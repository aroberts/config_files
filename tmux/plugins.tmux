tmux_plugin_root='~/.tmux/tmux-plugins'

set -g @resurrect-save 'S'
set -g @resurrect-restore 'R'
set -g @resurrect-strategy-vim 'dotsession'
# resurrect resolves strategies only inside its own strategies/ dir.
run-shell 'ln -sf ../../../scripts/resurrect-vim-dotsession.sh #{tmux_plugin_root}/tmux-resurrect/strategies/vim_dotsession.sh'
set -g @resurrect-processes 'claude'
# Save each pane's full history so restored panes show their last screen.
set -g @resurrect-capture-pane-contents 'on'
set -g @resurrect-hook-post-save-layout '~/.tmux/scripts/resurrect-claude-save.sh'
# resurrect.tmux sets @resurrect-save-script-path itself, so point it at the
# single-instance wrapper only after the plugin finishes loading.
run-shell -b '#{tmux_plugin_root}/tmux-resurrect/resurrect.tmux && tmux set -g @resurrect-save-script-path "$HOME/.tmux/scripts/resurrect-save-locked.sh"'

set -g @logging_key 'O'
set -g @screen-capture-key 'o'
set -g @save-complete-history-key 'C-o'

run-shell -b '#{tmux_plugin_root}/tmux-logging/logging.tmux'
run-shell -b '#{tmux_plugin_root}/tmux-yank/yank.tmux'

# auto-restore session on tmux server start
set -g @continuum-restore 'on'
run-shell -b '#{tmux_plugin_root}/tmux-continuum/continuum.tmux'

