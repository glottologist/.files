function tks --description "Kill a tmux target or all sessions matching a quoted * pattern"
    if test (count $argv) -ne 1; or test -z "$argv[1]"
        echo 'Usage: tks <target> or tks "irys - pr - *"' >&2
        return 2
    end

    set -lx TERM foot
    set -l target "$argv[1]"
    if not string match -qr -- '\*' "$target"
        command tmux kill-session -t "$target"
        return $status
    end

    set -l sessions (command tmux list-sessions -F '#{session_id} #{session_name}')
    or return $status

    # Queue all kills before a matching session can close this shell.
    set -l commands
    for session in $sessions
        set -l fields (string split -m 1 ' ' -- "$session")
        string match -q -- "$target" "$fields[2]"
        or continue
        if set -q commands[1]
            set -a commands ';'
        end
        set -a commands kill-session -t "$fields[1]"
    end

    if not set -q commands[1]
        echo "tks: no sessions match '$target'" >&2
        return 1
    end
    command tmux $commands
end
