store() {
    local pins calc_label monitor_label files_label
    while :; do
        pins=$(workspace pins) || { pause_ui; return; }
        calc_label='[ ]'; monitor_label='[ ]'; files_label='[ ]'
        case " $pins " in *' calc '*) calc_label='[+]' ;; esac
        case " $pins " in *' monitor '*) monitor_label='[+]' ;; esac
        case " $pins " in *' files '*) files_label='[+]' ;; esac
        menu 'iStore  /  Apps|iStore  /  Програми' \
            1 'Calculator|Калькулятор' 2 'Monitor|Монітор' 3 'Files|Файли' \
            4 'Snake+  /  Pulse' 5 'Notes|Нотатки' \
            6 'Tasks|Завдання' 7 'Focus timer|Таймер фокусування' \
            c "$calc_label Pin calculator|$calc_label Ярлик калькулятора" \
            m "$monitor_label Pin monitor|$monitor_label Ярлик монітора" \
            f "$files_label Pin files|$files_label Ярлик файлів" \
            q 'Back|Назад' || return
        case $CHOICE in
            1) calculator ;;
            2) monitor ;;
            3) files ;;
            4) play_pulse ;;
            5) notes ;;
            6) tasks ;;
            7) focus_timer ;;
            c) workspace pin calc || pause_ui ;;
            m) workspace pin monitor || pause_ui ;;
            f) workspace pin files || pause_ui ;;
            q) return ;;
        esac
    done
}

calculator() {
    local expr='^([+-]?[0-9]+([.][0-9]+)?)[[:space:]]*([-+*/])[[:space:]]*([+-]?[0-9]+([.][0-9]+)?)$'
    screen 'Calculator|Калькулятор'
    printf '  12.5 * 4    +  -  *  /     q\n\n'
    while ask '>'; do
        [[ $ANSWER == q || -z $ANSWER ]] && return
        if [[ $ANSWER =~ $expr ]]; then
            LC_ALL=C awk -v a="${BASH_REMATCH[1]}" -v op="${BASH_REMATCH[3]}" \
                -v b="${BASH_REMATCH[4]}" 'BEGIN {
                    if (op == "/" && b == 0) exit 1
                    result = op == "+" ? a+b : op == "-" ? a-b : op == "*" ? a*b : a/b
                    printf "  = %.12g\n", result
                }' && continue
        fi
        printf '  %s\n' "$(t 'Invalid expression or division by zero.|Хибний вираз або ділення на нуль.')"
    done
}

monitor() {
    screen 'Monitor|Монітор'
    printf '  %s  /  Bash %s  /  %s\n\n' "$(uname -sm)" "$BASH_VERSION" "$(python3 --version)"
    uptime
    df -h "$DATA"
    printf '\n  %s   %s\n' "$(t 'Storage|Сховище')" "$DATA"
    pause_ui
}

files() {
    screen 'Workspace files|Файли системи'
    printf '  %s\n\n' "$DATA"
    local file
    for file in workspace.json profile.json system.log; do
        if [[ -f $DATA/$file && ! -L $DATA/$file ]]; then
            printf '  %-20s %s B\n' "$file" "$(wc -c < "$DATA/$file")"
        fi
    done
    printf '\n  %s\n' "$(t 'Backups|Резервні копії')"
    workspace list
    pause_ui
}

play_pulse() {
    local best score
    screen 'Snake+  /  Pulse'
    if (( ! INTERACTIVE )); then
        printf '%s\n' "$(t 'Use an interactive terminal.|Потрібен інтерактивний термінал.')"
        return
    fi
    best=$(workspace best) || { pause_ui; return; }
    # Send the curses screen to the terminal, capture only the final score.
    if score=$(python3 -I -B "$ROOT/lib/pulse.py" "$best" "$LANGUAGE_OS" 3>&1 >&2); then
        printf '  %s  %s\n' "$(t 'Score|Рахунок')" "$score"
        if (( score > best )); then
            workspace score "$score"
        fi
    fi
    pause_ui
}
