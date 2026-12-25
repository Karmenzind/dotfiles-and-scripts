# Tab completion for kd (command-line dictionary): flags and query words.
#
# kd prints the script itself (`kd --completion fish`), so it always matches
# the installed version. Running kd at every fish start would cost a process,
# so a stub is registered here and the real script is loaded the first time kd
# is completed; the script then replaces the stub. A kd too old to know the
# flag prints something else, which is ignored.

if type -q kd
    function __kz_kd_complete
        if not functions -q __kd_perform_completion
            set -l script (kd --completion fish 2>/dev/null | string collect)
            if string match -q '*--generate-shell-completion*' -- "$script"
                printf '%s\n' "$script" | source
            else
                complete -c kd -e
                return
            end
        end
        __kd_perform_completion
    end

    complete -c kd -f -k -a '(__kz_kd_complete)'
end
