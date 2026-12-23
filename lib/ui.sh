# English and Ukrainian captions are separated by a single bar.
init_ui() {
    case ${CONTROL_OS_LANG:-${LC_ALL:-${LC_MESSAGES:-${LANG:-en}}}} in
        uk*) LANGUAGE_OS=uk ;;
        *) LANGUAGE_OS=en ;;
    esac
    INTERACTIVE=0
    ACCENT='' MUTED='' RESET='' SELECTED=''
    if [[ -t 0 && -t 1 && ${TERM:-dumb} != dumb ]]; then
        INTERACTIVE=1
        if [[ -z ${NO_COLOR:-} ]]; then
            ACCENT=$'\033[1;96m' MUTED=$'\033[90m'
            SELECTED=$'\033[1;30;106m' RESET=$'\033[0m'
        fi
    fi
}

t() {
    if [[ $LANGUAGE_OS == uk ]]; then printf '%s' "${1#*|}"
    else printf '%s' "${1%%|*}"; fi
}

screen() {
    (( INTERACTIVE )) && printf '\033[H\033[2J'
    printf '\n  %s◈  ControlOS%s   %s2.0   /   %s%s\n' "$ACCENT" "$RESET" "$MUTED" "$(t "$1")" "$RESET"
    printf '  %s────────────────────────────────────%s\n\n' "$MUTED" "$RESET"
}

ask() {
    printf '  %s ' "$(t "$1")"
    IFS= read -r ANSWER
}

pause_ui() {
    (( INTERACTIVE )) && ask 'Enter to return|Enter, щоб повернутися'
    return 0
}

# Pass pairs of shortcuts and captions after the title.
menu() {
    local clock=0
    if [[ $1 == --clock ]]; then clock=1; shift; fi
    local title=$1 key rest i selected=0
    local keys=() labels=()
    shift
    while (( $# )); do
        keys+=("$1")
        labels+=("$(t "$2")")
        shift 2
    done
    local count=${#keys[@]}
    while :; do
        screen "$title"
        for ((i=0; i<count; i++)); do
            if (( i == selected && INTERACTIVE )); then
                printf '  %s ▸ %s  %s %s\n' "$SELECTED" "${keys[i]}" "${labels[i]}" "$RESET"
            else
                printf '     %s%s%s  %s\n' "$ACCENT" "${keys[i]}" "$RESET" "${labels[i]}"
            fi
        done
        if (( INTERACTIVE )); then
            printf '\n  %s%s%s ' "$MUTED" "$(t '↑ ↓  Enter  or shortcut|↑ ↓  Enter  або клавіша')" "$RESET"
            if (( clock )) && [[ $title == 'Focus '* || $title == 'Фокус '* ]]; then
                if ! IFS= read -rsn1 -t 1 key; then
                    [[ -t 0 ]] || return 1
                    title=$(workspace timer) || return 1
                    continue
                fi
            else
                IFS= read -rsn1 key || return 1
            fi
            case $key in
                $'\033')
                    IFS= read -rsn2 -t 1 rest || continue
                    case $rest in
                        '[A'|'OA') selected=$(( (selected + count - 1) % count )) ;;
                        '[B'|'OB') selected=$(( (selected + 1) % count )) ;;
                    esac
                    continue ;;
                '') key=${keys[selected]} ;;
            esac
        else
            ask 'Select >|Вибір >' || return 1
            key=$ANSWER
        fi
        for i in "${keys[@]}"; do
            if [[ $key == "$i" ]]; then CHOICE=$key; return 0; fi
        done
    done
}

workspace() {
    python3 -I -B "$ROOT/lib/workspace.py" "$DATA" "$LANGUAGE_OS" "$@"
}
