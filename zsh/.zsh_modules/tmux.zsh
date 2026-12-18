# Automatically start one tmux session for each interactive terminal.
_zsh_auto_tmux_startup() {
    emulate -L zsh

    # Only attach from interactive shells connected to a real terminal.
    if [[ ! -o interactive || ! -t 0 || ! -t 1 ]]; then
        return 0
    fi

    # TMUX can be inherited by a separate terminal launched from inside tmux.
    # Skip only when this shell's terminal is the tmux pane's actual tty.
    if [[ -n "${TMUX:-}" ]]; then
        if command -v tmux >/dev/null 2>&1 && [[ -n "${TMUX_PANE:-}" ]]; then
            local current_tty pane_tty
            current_tty=$(command tty 2>/dev/null)
            pane_tty=$(tmux display-message -p -t "$TMUX_PANE" '#{pane_tty}' 2>/dev/null)
            if [[ -n "$pane_tty" && "$pane_tty" == "$current_tty" ]]; then
                return 0
            fi
        fi

        # Treat inherited but stale tmux variables as an outside terminal.
        unset TMUX TMUX_PANE
    fi

    # Fail closed to honor the requirement that terminal shells run in tmux.
    if ! command -v tmux >/dev/null 2>&1; then
        print -u2 -- 'zsh: tmux is required for interactive terminals but was not found in PATH.'
        print -u2 -- 'Install tmux, then open a new terminal.'
        exit 127
    fi

    local -i suffix=1
    local session_name

    while true; do
        if (( suffix == 1 )); then
            session_name='default'
        else
            session_name="default-${suffix}"
        fi

        # Creating a session connects to the existing server or starts one.
        # If another terminal claimed this name concurrently, try the next.
        if tmux new-session -d -s "$session_name" 2>/dev/null; then
            # Detaching (Ctrl-A, then d) intentionally returns to plain Zsh.
            if tmux attach-session -t "=${session_name}"; then
                return 0
            fi

            print -u2 -- "zsh: could not attach to tmux session '${session_name}'."
            exit 1
        fi

        if tmux has-session -t "=${session_name}" 2>/dev/null; then
            (( suffix++ ))
            continue
        fi

        print -u2 -- "zsh: could not create or attach tmux session '${session_name}'."
        print -u2 -- 'Check the tmux server and configuration, then open a new terminal.'
        exit 1
    done
}
