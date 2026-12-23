notes() {
    local number
    while menu 'Notes|Нотатки' \
        1 'All notes|Усі нотатки' 2 'New note|Нова нотатка' \
        3 'Search|Пошук' 4 'Import from v1|Імпорт із v1' \
        5 'Clear notes|Очистити нотатки' 6 'Delete one|Видалити одну' \
        7 'Export to text|Експорт у текстовий файл' q 'Back|Назад'; do
        screen 'Notes|Нотатки'
        case $CHOICE in
            1) workspace show ;;
            2) ask 'Text >|Текст >' || return
               printf '%s\n' "$ANSWER" | workspace add && log_event INFO 'Note added' ;;
            3) ask 'Find >|Знайти >' || return
               workspace show "$ANSWER" ;;
            4) printf '  %s\n' '~/ControlOS_Settings/user_notes.txt'
               ask 'Type IMPORT to copy notes >|Введіть IMPORT для імпорту >' || return
               [[ $ANSWER == IMPORT ]] && workspace import ;;
            5) ask 'Type CLEAR to erase all notes >|Введіть CLEAR, щоб стерти всі нотатки >' || return
               [[ $ANSWER == CLEAR ]] && workspace clear && log_event INFO 'Notes cleared' ;;
            6) workspace show || { pause_ui; continue; }
               ask 'Note number (Enter cancels) >|Номер нотатки (Enter скасовує) >' || return
               number=$ANSWER
               [[ -n $number ]] || continue
               ask 'Type DELETE to confirm >|Для підтвердження введіть DELETE >' || return
               [[ $ANSWER == DELETE ]] && workspace delete "$number" && log_event INFO 'Note removed' ;;
            7) workspace export ;;
            q) return ;;
        esac
        pause_ui
    done
}
