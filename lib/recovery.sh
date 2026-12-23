recovery() {
    local id result item n
    local ids=()
    while menu 'Recovery|Відновлення' \
        1 'Back up workspace|Створити копію' \
        2 'Restore a backup|Відновити з копії' \
        3 'Reset workspace|Скинути дані' \
        4 'System check|Перевірити систему' q 'Back|Назад'; do
        screen 'Recovery|Відновлення'
        case $CHOICE in
            1) workspace backup && log_event INFO 'Backup created' ;;
            2) result=$(workspace ids) || { pause_ui; continue; }
               if [[ -z $result ]]; then
                   printf '  %s\n' "$(t 'No backups yet.|Копій поки немає.')"
                   pause_ui
                   continue
               fi
               # Keep the displayed order even if another session makes a backup.
               ids=()
               while IFS= read -r item; do
                   ids+=("$item")
                   printf '  %3d  %s-%s-%s  %s:%s:%s\n' "${#ids[@]}" \
                       "${item:0:4}" "${item:4:2}" "${item:6:2}" "${item:9:2}" "${item:11:2}" "${item:13:2}"
               done <<< "$result"
               ask 'Backup number (Enter cancels) >|Номер копії (Enter скасовує) >' || return
               id=''
               for n in "${!ids[@]}"; do
                   [[ $ANSWER == "$((n+1))" ]] && id=${ids[n]}
               done
               [[ -n $id ]] || continue
               ask 'Type RESTORE to replace workspace >|Введіть RESTORE для заміни даних >' || return
               [[ $ANSWER == RESTORE ]] && workspace restore "$id" && log_event INFO 'Backup restored' ;;
            3) t 'Notes, tasks, timer, pins and scores will be backed up and cleared.|Буде створено копію та очищено нотатки, завдання, таймер, ярлики й рекорди.'
               printf '\n'
               ask 'Type RESET to confirm >|Для підтвердження введіть RESET >' || return
               [[ $ANSWER == RESET ]] && workspace reset && log_event WARN 'Workspace reset' ;;
            4) "$BASH" "$ROOT/boot.check" ;;
            q) return ;;
        esac
        pause_ui
    done
}
