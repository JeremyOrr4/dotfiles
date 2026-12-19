# Automatically put each interactive terminal inside tmux.

# Run a tmux client command. Succeeds if tmux worked, or if it ran a real
# session for more than a second (e.g. `tmux kill-server` makes the client
# exit with an error, but that should still drop you to plain Zsh).
_zsh_auto_tmux_client() {
    local -F start=$EPOCHREALTIME
    tmux "$@" && return 0
    (( EPOCHREALTIME - start > 1 ))
}

_zsh_auto_tmux_startup() {
    emulate -L zsh

    # Only attach from interactive shells connected to a real terminal.
    if [[ ! -o interactive || ! -t 0 || ! -t 1 ]]; then
        return 0
    fi

    # Already inside tmux (this also covers Neovim terminals opened in tmux,
    # which have their own tty but should not start a nested tmux).
    if [[ -n "${TMUX:-}" ]]; then
        return 0
    fi

    # Skip terminals embedded in editors.
    if [[ -n "${NVIM:-}" || -n "${INSIDE_EMACS:-}" ]]; then
        return 0
    fi
    case "${TERM_PROGRAM:-}" in
        vscode|zed) return 0 ;;
    esac

    # Skip SSH logins: avoids tmux inside tmux when connecting from a local
    # tmux pane. Run `tmux` by hand on the remote machine when wanted.
    if [[ -n "${SSH_CONNECTION:-}${SSH_TTY:-}" ]]; then
        return 0
    fi

    # Fall back to plain Zsh instead of exiting, so a missing or broken tmux
    # never leaves you without a working terminal.
    if ! command -v tmux >/dev/null 2>&1; then
        print -u2 -- 'zsh: tmux not found in PATH; starting plain Zsh.'
        return 0
    fi

    zmodload zsh/datetime zsh/system 2>/dev/null

    # Reuse a detached auto-created session first, so closing a terminal
    # window doesn't leave sessions piling up forever.
    # Several windows opening at once (e.g. Ghostty restoring windows) must
    # not all pick the same session: under a lock, each terminal marks the
    # session it picks with @auto_claim, and others skip fresh claims.
    local lockfile="${TMPDIR:-/tmp}/zsh-auto-tmux-${UID}.lock" lockfd=
    : >> "$lockfile" 2>/dev/null &&
        zsystem flock -t 2 -f lockfd "$lockfile" 2>/dev/null

    local entry attached claim name reuse=
    for entry in ${(f)"$(tmux list-sessions -F '#{session_attached}:#{@auto_claim}:#{session_name}' 2>/dev/null)"}; do
        attached=${entry%%:*}
        entry=${entry#*:}
        claim=${entry%%:*}
        name=${entry#*:}
        [[ "$attached" == 0 && "$name" == (default|default-<->) ]] || continue
        (( EPOCHSECONDS - ${claim:-0} < 5 )) && continue
        tmux set-option -t "=${name}" @auto_claim "$EPOCHSECONDS" 2>/dev/null || continue
        reuse=$name
        break
    done

    [[ -n "$lockfd" ]] && zsystem flock -u "$lockfd"

    # Detaching (Ctrl-A, then d) intentionally returns to plain Zsh.
    if [[ -n "$reuse" ]] && _zsh_auto_tmux_client attach-session -t "=${reuse}"; then
        return 0
    fi

    # Otherwise create the first free name: default, default-2, default-3, ...
    local -i suffix=1
    local session_name
    while (( suffix <= 100 )); do
        if (( suffix == 1 )); then
            session_name='default'
        else
            session_name="default-${suffix}"
        fi

        if tmux has-session -t "=${session_name}" 2>/dev/null; then
            (( suffix++ ))
            continue
        fi

        # Create and attach in one step so no other terminal can grab the
        # session between creation and attach.
        _zsh_auto_tmux_client new-session -s "$session_name" && return 0

        # Another terminal took this name at the same moment; try the next.
        if tmux has-session -t "=${session_name}" 2>/dev/null; then
            (( suffix++ ))
            continue
        fi
        break
    done

    print -u2 -- 'zsh: could not start tmux; starting plain Zsh.'
    return 0
}
