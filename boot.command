#!/usr/bin/env bash
# One entry point for Finder, terminal and legacy shortcuts.
umask 077
unset CDPATH
ROOT=$(cd -P -- "$(dirname -- "$0")" && pwd) || exit 1
case ${1:-} in
    --help|-h)
        echo "Usage: boot.command [--check|--bios|--recovery|--notes|--store|--snake|--password|--logs|--monitor|--files|--calc|--tasks|--focus]"
        echo "CONTROL_OS_HOME=/absolute/data/path   CONTROL_OS_LANG=uk|en   NO_COLOR=1"
        exit 0 ;;
    --check) exec "$BASH" "$ROOT/boot.check" ;;
    ''|--bios|--recovery|--notes|--store|--snake|--password|--logs|--monitor|--files|--calc|--tasks|--focus) ;;
    *) echo "Unknown option. Try --help." >&2; exit 2 ;;
esac
"$BASH" "$ROOT/boot.check" || exit 1
DATA=${CONTROL_OS_HOME:-${HOME:?Missing HOME}/.controlos}
python3 -I -B "$ROOT/lib/account.py" check "$DATA" || exit 1
for module in ui logger notes recovery apps planner desktop; do
    source "$ROOT/lib/$module.sh" || exit 1
done
init_ui
trap 'exit 130' INT
trap 'exit 143' TERM HUP
screen 'Sign in|Вхід'
if ! python3 -I -B "$ROOT/lib/account.py" login "$DATA" "$LANGUAGE_OS"; then
    log_event WARN 'Login cancelled or denied'
    exit 1
fi
log_event INFO 'Session started'
case ${1:-} in
    --bios) bios ;;
    --recovery) recovery ;;
    --notes) notes ;;
    --store) store ;;
    --snake) play_pulse ;;
    --password) change_password ;;
    --logs) logs ;;
    --monitor) monitor ;;
    --files) files ;;
    --calc) calculator ;;
    --tasks) tasks ;;
    --focus) focus_timer ;;
    *) desktop ;;
esac
log_event INFO 'Session closed'
