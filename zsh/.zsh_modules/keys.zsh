# Apple-style line editing. kitty.conf sends these codes for cmd keys.
bindkey '^U'  backward-kill-line  # cmd+backspace: delete to start of line
bindkey '^[K' kill-line           # cmd+fn+delete: delete to end of line
