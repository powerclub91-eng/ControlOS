log_event() {
    local file="$DATA/system.log"
    [[ ! -L $file && ( ! -e $file || -f $file ) ]] || return 1
    printf '[%s] [%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" "$2" >> "$file"
}

logs() {
    screen 'Activity|Журнал подій'
    if [[ -f $DATA/system.log && ! -L $DATA/system.log ]]; then
        tail -n 20 "$DATA/system.log" | LC_ALL=C tr -d '\000-\011\013-\037\177'
    fi
    pause_ui
}
