desktop() {
    local pins shortcuts
    while :; do
        shortcuts=()
        if pins=$(workspace pins); then
            case " $pins " in *' calc '*) shortcuts+=(c 'Calculator|Калькулятор') ;; esac
            case " $pins " in *' monitor '*) shortcuts+=(m 'Monitor|Монітор') ;; esac
            case " $pins " in *' files '*) shortcuts+=(f 'Files|Файли') ;; esac
        else
            pause_ui
            recovery
            return
        fi
        menu 'Desktop|Робочий стіл' \
            1 'Notes|Нотатки' 2 'Activity log|Журнал подій' \
            3 'Snake+  /  Pulse' 4 'Recovery|Відновлення' \
            5 'iStore  /  Apps|iStore  /  Програми' \
            "${shortcuts[@]}" b 'BIOS  /  Settings|BIOS  /  Налаштування' \
            q 'Sign out|Вийти' || return
        case $CHOICE in
            1) notes ;;
            2) logs ;;
            3) play_pulse ;;
            4) recovery ;;
            5) store ;;
            b) bios ;;
            c) calculator ;;
            m) monitor ;;
            f) files ;;
            q) return ;;
        esac
    done
}

change_password() {
    screen 'Change password|Зміна пароля'
    python3 -I -B "$ROOT/lib/account.py" change "$DATA" "$LANGUAGE_OS" &&
        log_event INFO 'Password changed'
    pause_ui
}

bios() {
    while menu BIOS \
        1 'System info|Система' 2 'Change password|Змінити пароль' \
        3 'Recovery|Відновлення' 4 'English  /  Українська' q 'Back|Назад'; do
        case $CHOICE in
            1) monitor ;;
            2) change_password ;;
            3) recovery ;;
            4) if [[ $LANGUAGE_OS == uk ]]; then LANGUAGE_OS=en; else LANGUAGE_OS=uk; fi ;;
            q) return ;;
        esac
    done
}
