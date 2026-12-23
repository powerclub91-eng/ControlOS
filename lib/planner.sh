tasks() {
    while menu 'Tasks|Завдання' \
        1 'View checklist|Переглянути список' 2 'Add task|Нове завдання' \
        3 'Complete or reopen|Виконати або відкрити знову' \
        4 'Clear completed|Очистити виконані' \
        5 'Focus timer|Таймер фокусування' q 'Back|Назад'; do
        screen 'Tasks|Завдання'
        case $CHOICE in
            1) workspace tasks ;;
            2) ask 'Task >|Завдання >' || return
               printf '%s\n' "$ANSWER" | workspace task-add && workspace tasks ;;
            3) workspace tasks || { pause_ui; continue; }
               ask 'Task number >|Номер завдання >' || return
               [[ -n $ANSWER ]] && workspace task-toggle "$ANSWER" && workspace tasks ;;
            4) workspace tasks || { pause_ui; continue; }
               ask 'Type CLEAR to remove completed tasks >|Введіть CLEAR, щоб прибрати виконані >' || return
               [[ $ANSWER == CLEAR ]] && workspace task-clear ;;
            5) focus_timer; continue ;;
            q) return ;;
        esac
        pause_ui
    done
}

focus_timer() {
    local status
    while status=$(workspace timer); do
        menu --clock "$status" 1 'Focus 25 min|Фокус 25 хв' \
            2 'Break 5 min|Перерва 5 хв' 3 'Custom duration|Своя тривалість' \
            p 'Pause or resume|Пауза або продовження' \
            s 'Stop|Зупинити' r 'Refresh|Оновити' q 'Back|Назад' || return
        case $CHOICE in
            1) workspace timer-start 25 || pause_ui ;;
            2) workspace timer-start 5 || pause_ui ;;
            3) ask 'Minutes (1–180) >|Хвилини (1–180) >' || return
               workspace timer-start "$ANSWER" || pause_ui ;;
            p) workspace timer-toggle || pause_ui ;;
            s) workspace timer-stop || pause_ui ;;
            r) continue ;;
            q) return ;;
        esac
    done
}
