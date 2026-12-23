#!/usr/bin/env bash
# ControlOS 2.1 • Single-file terminal desktop
# Copyright (c) 2025 Arsenii • MIT License
# Run with bash ControlOS.command --help
umask 077
unset CDPATH
VERSION=2.1

# Feed Python the embedded source on stdin. Save the caller's input on
# descriptor 9 for interactive prompts, pipes and curses.
engine() {
    python3 -I -B - "$@" 9<&0 <<'CONTROL_OS_PYTHON'
"""ControlOS data, account, planner and game routines."""
from contextlib import contextmanager
from datetime import datetime
from pathlib import Path
import curses
import fcntl
import getpass
import hashlib
import hmac
import json
import os
import random
import re
import secrets
import shutil
import sys
import tempfile
import time


# Private files

def private_directory(path):
    if not path.is_absolute() or path.is_symlink() or path == Path("/"):
        raise ValueError("Choose an absolute, private data directory")
    path.mkdir(mode=0o700, parents=True, exist_ok=True)
    stat = path.stat()
    if stat.st_uid != os.getuid() or stat.st_mode & 0o077:
        raise ValueError(f"{path} must be owned by you with mode 700")


@contextmanager
def locked(directory):
    private_directory(directory)
    fd = os.open(directory, os.O_RDONLY)
    try:
        fcntl.flock(fd, fcntl.LOCK_EX)
        yield
    finally:
        os.close(fd)


def read_json(path):
    if path.is_symlink() or not path.is_file():
        raise ValueError(f"Expected a regular file: {path.name}")
    return json.loads(path.read_text(encoding="utf-8"))


def save_json(path, data):
    if path.is_symlink():
        raise ValueError("Cannot replace a symbolic link")
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False,
                                     mode="w", encoding="utf-8") as output:
        try:
            json.dump(data, output, ensure_ascii=False, indent=2)
            output.write("\n")
            output.flush()
            os.fsync(output.fileno())
            output.close()
            os.replace(output.name, path)
        finally:
            Path(output.name).unlink(missing_ok=True)


def clean(text):
    return (isinstance(text, str) and text.strip()
            and all(char.isprintable() for char in text))


# Local account

ROUNDS = 600_000


def prompt(label, secret=False):
    if sys.stdin.isatty():
        return getpass.getpass(label) if secret else input(label)
    # Share a pipeline with the Bash menus without buffering their next command.
    print(label, flush=True)
    line = bytearray()
    while True:
        char = os.read(0, 1)
        if not char:
            raise EOFError
        if char == b"\n":
            return line.decode("utf-8")
        line.extend(char)


def derive(password, salt, rounds):
    return hashlib.pbkdf2_hmac("sha256", password.encode(), salt, rounds)


def account(command, directory, language="en"):
    def t(en, uk):
        return uk if language == "uk" else en

    private_directory(directory)
    profile = directory / "profile.json"
    existing = profile.exists() or profile.is_symlink()
    if existing:
        record = read_json(profile)
        if not isinstance(record, dict) or record.get("version") != 1:
            raise ValueError("Invalid profile")
        name = record["name"]
        rounds = record["rounds"]
        salt = bytes.fromhex(record["salt"])
        digest = bytes.fromhex(record["digest"])
        if (not clean(name) or type(rounds) is not int or not ROUNDS <= rounds <= 2_000_000
                or len(salt) != 16 or len(digest) != 32):
            raise ValueError("Invalid profile")
        print(t("Account", "Профіль"), name, flush=True)
        for _ in range(3):
            password = prompt(t("Password > ", "Пароль > "), True)
            if hmac.compare_digest(derive(password, salt, rounds), digest):
                break
            print(t("Incorrect password.", "Хибний пароль."))
        else:
            raise SystemExit(1)
        if command == "login":
            return
    else:
        print(t("Create your local profile", "Створіть локальний профіль"))
        name = prompt(t("Name > ", "Ім’я > ")).strip()
        if not clean(name) or len(name) > 40:
            raise ValueError(t("Use 1–40 visible characters.", "Введіть від 1 до 40 видимих символів."))

    password = prompt(t("New password (8+ characters) > ", "Новий пароль (від 8 символів) > "), True)
    if len(password) < 8 or not password.strip():
        raise ValueError(t("Choose a longer password.", "Оберіть довший пароль."))
    if password != prompt(t("Confirm > ", "Підтвердьте > "), True):
        raise ValueError(t("Passwords differ.", "Паролі не збігаються."))
    salt = secrets.token_bytes(16)
    new_record = dict(version=1, name=name, salt=salt.hex(), rounds=ROUNDS,
                      digest=derive(password, salt, ROUNDS).hex())
    with locked(directory):
        if (existing and read_json(profile) != record) or (not existing and profile.exists()):
            raise ValueError("Profile changed. Please sign in again.")
        save_json(profile, new_record)
    print(t("Profile saved.", "Профіль збережено."))


# Tasks, timer and export

def valid_plan(state):
    tasks = state["tasks"]
    if not isinstance(tasks, list) or type(state["next_id"]) is not int or state["next_id"] < 1:
        return False
    ids = set()
    for task in tasks:
        if not (isinstance(task, dict) and task.keys() == {"id", "title", "done"}
                and type(task["id"]) is int and 0 < task["id"] < state["next_id"]
                and task["id"] not in ids and clean(task["title"]) and type(task["done"]) is bool):
            return False
        ids.add(task["id"])
    timer = state["timer"]
    # Positive is a deadline, negative is remaining seconds on pause, zero is idle.
    return type(timer) is int and -10800 <= timer <= 253402300799


def show_tasks(state, t):
    tasks = state["tasks"]
    done = sum(task["done"] for task in tasks)
    print(f"  {done}/{len(tasks)}", t("completed", "виконано"))
    for task in sorted(tasks, key=lambda item: item["done"]):
        mark = "x" if task["done"] else " "
        print(f"  {task['id']:>3}  [{mark}] {task['title']}")


def change_tasks(state, action, arg, t):
    if action == "task-add":
        title = sys.stdin.readline().strip()
        if not clean(title) or len(title) > 200:
            raise ValueError(t("Use 1–200 characters.", "Введіть від 1 до 200 символів."))
        state["tasks"].append(dict(id=state["next_id"], title=title, done=False))
        state["next_id"] += 1
    elif action == "task-toggle":
        for task in state["tasks"]:
            if str(task["id"]) == arg:
                task["done"] = not task["done"]
                return
        raise ValueError(t("Unknown task.", "Завдання не знайдено."))
    elif action == "task-clear":
        state["tasks"] = [task for task in state["tasks"] if not task["done"]]
    else:
        raise ValueError("Unknown task action")


def timer_label(timer, t):
    if timer == 0:
        return t("Ready", "Готово")
    remaining = -timer if timer < 0 else timer - int(time.time())
    if remaining <= 0:
        return t("Time's up!", "Час вийшов!")
    mode = t("Paused", "Пауза") if timer < 0 else t("Focus", "Фокус")
    minutes, seconds = divmod(remaining, 60)
    return f"{mode} {minutes:02}:{seconds:02}"


def change_timer(timer, action, arg, t):
    now = int(time.time())
    if action == "timer-stop":
        return 0
    if action == "timer-toggle":
        if timer < 0:
            return now - timer
        if timer > now:
            return -min(10800, timer - now)
        raise ValueError(t("Start a timer first.", "Спочатку запустіть таймер."))
    if action != "timer-start" or not arg.isdecimal() or not 1 <= int(arg) <= 180:
        raise ValueError(t("Choose 1–180 minutes.", "Оберіть від 1 до 180 хвилин."))
    if timer < 0 or timer > now:
        raise ValueError(t("Stop the current timer first.", "Спочатку зупиніть таймер."))
    return now + int(arg) * 60


def export_notes(directory, notes, t):
    if not notes:
        raise ValueError(t("No notes to export.", "Немає нотаток для експорту."))
    folder = directory / "exports"
    private_directory(folder)
    target = folder / datetime.now().strftime("notes-%Y%m%d-%H%M%S-%f.txt")
    with target.open("x", encoding="utf-8") as stream:
        stream.write("\n".join(notes) + "\n")
    print(t("Exported to", "Експортовано до"), target)


# Workspace and recovery

APPS = ("calc", "monitor", "files")
SNAPSHOT = re.compile(r"[0-9]{8}-[0-9]{6}-[0-9]{6}")


def empty():
    return dict(version=2, notes=[], pins=[], best=0, tasks=[], next_id=1, timer=0)


def validate(state):
    # The original desktop build stored only notes, pins and the Pulse score.
    if (isinstance(state, dict) and state.keys() == {"version", "notes", "pins", "best"}
            and type(state["version"]) is int and state["version"] == 1):
        state = dict(state, version=2, tasks=[], next_id=1, timer=0)
    if not (isinstance(state, dict) and state.keys() == empty().keys()
            and type(state["version"]) is int and state["version"] == 2 and valid_plan(state)
            and type(state["best"]) is int
            and 0 <= state["best"] <= 9999
            and isinstance(state["notes"], list) and all(map(clean, state["notes"]))
            and isinstance(state["pins"], list) and all(p in APPS for p in state["pins"])):
        raise ValueError("Invalid workspace. Open --recovery.")
    return state


def snapshot(folder, state):
    private_directory(folder)
    name = datetime.now().strftime("%Y%m%d-%H%M%S-%f")
    target = folder / (name + ".json")
    if target.exists():
        raise ValueError("Backup already exists")
    save_json(target, state)
    print("  +", name)


def run(directory, lang, action, arg=""):
    def t(en, uk):
        return uk if lang == "uk" else en

    path = directory / "workspace.json"
    backups = directory / "backups"
    if action in ("restore", "list", "ids"):
        private_directory(backups)
        if action in ("list", "ids"):
            names = sorted(p.stem for p in backups.glob("*.json")
                           if SNAPSHOT.fullmatch(p.stem) and p.is_file() and not p.is_symlink())
            if names:
                print("\n".join(reversed(names)))
            elif action == "list":
                print(t("No backups yet.", "Копій поки немає."))
            return
        if not SNAPSHOT.fullmatch(arg):
            raise ValueError(t("Invalid backup ID.", "Хибний номер копії."))
        restored = validate(read_json(backups / (arg + ".json")))

    try:
        if path.is_symlink():
            raise ValueError("Refusing workspace link")
        state = validate(read_json(path)) if path.exists() else empty()
    except (ValueError, RecursionError):
        if action != "restore" or path.is_symlink() or not path.is_file():
            raise
        # Preserve malformed bytes even when the old workspace cannot be parsed.
        damaged = backups / (datetime.now().strftime("%Y%m%d-%H%M%S-%f") + ".damaged")
        with damaged.open("xb") as output:
            output.write(path.read_bytes())
        print("  +", damaged.name)
        save_json(path, restored)
        return

    notes = state["notes"]
    pins = state["pins"]
    if action == "tasks":
        show_tasks(state, t)
        return
    if action == "timer":
        print(timer_label(state["timer"], t))
        return
    if action == "dashboard":
        left = sum(not task["done"] for task in state["tasks"])
        label = timer_label(state["timer"], t) if state["timer"] else t("Focus timer", "Таймер фокусування")
        print(left, " ".join(pins), label, sep="|")
        return
    if action == "export":
        export_notes(directory, notes, t)
        return
    if action == "show":
        matches = [f"  {i:>3}  {note}" for i, note in enumerate(notes, 1)
                   if arg.casefold() in note.casefold()]
        print("\n".join(matches) or t("No matching notes.", "Нотаток не знайдено."))
        return
    if action == "pins":
        print(*pins)
        return
    if action == "best":
        print(state["best"])
        return
    if action == "backup":
        snapshot(backups, state)
        return
    if action == "restore":
        snapshot(backups, state)
        state = restored
    elif action == "reset":
        snapshot(backups, state)
        state = empty()
    elif action == "pin" and arg in APPS:
        if arg in pins:
            pins.remove(arg)
        else:
            pins.append(arg)
    elif action.startswith("task-"):
        if action == "task-clear":
            if not any(task["done"] for task in state["tasks"]):
                print(t("No completed tasks.", "Немає виконаних завдань."))
                return
            snapshot(backups, state)
        change_tasks(state, action, arg, t)
    elif action.startswith("timer-"):
        state["timer"] = change_timer(state["timer"], action, arg, t)
    elif action == "score":
        state["best"] = max(state["best"], int(arg))
    elif action == "add":
        note = sys.stdin.readline().rstrip("\n")
        if not clean(note):
            raise ValueError(t("Enter a nonempty note.", "Введіть текст нотатки."))
        notes.append(datetime.now().strftime("%Y-%m-%d %H:%M  ") + note)
    elif action == "import":
        source = Path.home() / "ControlOS_Settings" / "user_notes.txt"
        if source.is_symlink() or not source.is_file():
            raise ValueError(t("Legacy notes not found.", "Старих нотаток не знайдено."))
        lines = source.read_text(encoding="utf-8").expandtabs().splitlines()
        seen = set(notes)
        additions = [s for s in dict.fromkeys(lines) if clean(s) and s not in seen]
        if not additions:
            print(t("No new notes.", "Нових нотаток немає."))
            return
        snapshot(backups, state)
        notes.extend(additions)
    elif action == "delete":
        if not arg.isdecimal() or not 1 <= int(arg) <= len(notes):
            raise ValueError(t("Unknown note number.", "Невідомий номер нотатки."))
        snapshot(backups, state)
        del notes[int(arg) - 1]
    elif action == "clear":
        snapshot(backups, state)
        notes.clear()
    else:
        raise ValueError("Unknown action")
    save_json(path, validate(state))
    print(t("Saved.", "Збережено."))


# Snake+ Pulse

WIDTH, HEIGHT = 28, 12
DIRECTIONS = {
    curses.KEY_UP: (0, -1), ord("w"): (0, -1),
    curses.KEY_DOWN: (0, 1), ord("s"): (0, 1),
    curses.KEY_LEFT: (-1, 0), ord("a"): (-1, 0),
    curses.KEY_RIGHT: (1, 0), ord("d"): (1, 0),
}


class Trail:
    def __init__(self):
        self.body = [(14, 6), (13, 6), (12, 6)]
        self.direction = (1, 0)
        self.spark = (21, 6)
        self.score = 0

    def bonus(self):
        return len(self.body) % 4 == 2

    def step(self, direction):
        dx, dy = self.direction
        if direction and direction != (-dx, -dy):
            self.direction = dx, dy = direction
        x, y = self.body[0]
        head = ((x + dx) % WIDTH, (y + dy) % HEIGHT)
        if head in self.body[:-1]:
            return False
        if head == self.spark:
            self.score += 3 if self.bonus() else 1
            self.body.insert(0, head)
            occupied = set(self.body)
            free = [(x, y) for x in range(WIDTH) for y in range(HEIGHT)
                    if (x, y) not in occupied]
            if not free:
                return False
            self.spark = random.choice(free)
        else:
            self.body.pop()
            self.body.insert(0, head)
        return True


def play(win, best, uk):
    try:
        curses.curs_set(0)
    except curses.error:
        pass
    colors = curses.has_colors() and not os.getenv("NO_COLOR")
    if colors:
        curses.init_pair(1, curses.COLOR_CYAN, curses.COLOR_BLACK)
        curses.init_pair(2, curses.COLOR_YELLOW, curses.COLOR_BLACK)
    trail = Trail()
    paused = True
    while True:
        rows, cols = win.getmaxyx()
        if rows < 18 or cols < 36:
            raise SystemExit("Pulse requires 36 × 18.")
        left, top = (cols - WIDTH) // 2, (rows - HEIGHT) // 2
        win.erase()
        win.addstr(top - 3, left, f"PULSE   +{trail.score:03}    BEST {best:03}", curses.A_BOLD)
        edge = "+" + "-" * WIDTH + "+"
        win.addstr(top - 1, left - 1, edge)
        win.addstr(top + HEIGHT, left - 1, edge)
        for y in range(HEIGHT):
            win.addch(top + y, left - 1, "|")
            win.addch(top + y, left + WIDTH, "|")
        for i, (x, y) in enumerate(trail.body):
            win.addch(top + y, left + x, "o" if i else "@",
                      curses.color_pair(1) if colors else curses.A_BOLD)
        x, y = trail.spark
        win.addch(top + y, left + x, "$" if trail.bonus() else "*",
                  curses.color_pair(2) if colors else curses.A_BOLD)
        hint = "WASD    P: pause    Q: exit"
        if uk:
            hint = "WASD    P: пауза    Q: вихід"
        if paused:
            hint = "Enter  /  Старт    Q: вихід" if uk else "Enter  /  Play     Q: exit"
        win.addstr(top + HEIGHT + 1, left, hint)
        win.timeout(-1 if paused else max(75, 220 - trail.score * 5))
        key = win.getch()
        if key in (ord("q"), ord("Q")):
            return trail.score
        if key in (ord("p"), ord(" "), 10, 13):
            paused = not paused
        elif not paused and (key == -1 or key in DIRECTIONS):
            if not trail.step(DIRECTIONS.get(key)):
                return trail.score


def install(source, destination):
    target = Path(destination).expanduser()
    if target.is_dir():
        target = target / "ControlOS.command"
    # Exclusive creation protects existing files, including broken symlinks.
    with Path(source).open("rb") as incoming, target.open("xb") as output:
        try:
            shutil.copyfileobj(incoming, output)
            output.flush()
            os.fchmod(output.fileno(), 0o700)
        except BaseException:
            target.unlink(missing_ok=True)
            raise
    print("Installed", target)


def main(args):
    command, *args = args
    if sys.version_info < (3, 9):
        sys.exit("Requires Python 3.9+")
    if command == "check":
        if not hasattr(hashlib, "pbkdf2_hmac"):
            sys.exit("Python requires hashlib.pbkdf2_hmac")
        validate(empty())
    elif command == "install":
        install(*args)
    elif command == "pulse":
        score = curses.wrapper(play, int(args[0]), args[1] == "uk")
        os.write(3, str(score).encode("ascii"))
    elif command in ("login", "change"):
        account(command, Path(args[0]), args[1])
    elif command == "workspace":
        directory = Path(args[0])
        with locked(directory):
            run(directory, *args[1:])
    else:
        raise ValueError("Unknown internal action")


if __name__ == "__main__":
    try:
        # Python has finished reading the program. Restore standard input.
        os.dup2(9, 0)
        os.close(9)
        main(sys.argv[1:])
    except (EOFError, KeyboardInterrupt):
        raise SystemExit(1)
    except curses.error:
        sys.exit("Pulse requires a terminal with curses support.")
    except (ValueError, KeyError, TypeError, OSError, RecursionError) as error:
        sys.exit(f"ControlOS: {error}")
CONTROL_OS_PYTHON
}

system_check() {
    local tool fn
    "$BASH" -n -- "$0" || return 1
    for tool in python3 awk date df tail tr uname uptime wc; do
        command -v "$tool" >/dev/null || { echo "Missing command: $tool" >&2; return 1; }
    done
    for fn in engine init_ui menu desktop bios recovery notes tasks focus_timer store \
              play_pulse calculator monitor files logs workspace change_password; do
        declare -F "$fn" >/dev/null || { echo "Missing function: $fn" >&2; return 1; }
    done
    if ! engine check; then
        echo "Check Python 3.9+, curses and the ControlOS file." >&2
        return 1
    fi
    echo "ControlOS $VERSION  /  System check passed."
}

# Terminal interface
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
    printf '\n  %s◈  ControlOS%s   %s%s   /   %s%s\n' "$ACCENT" "$RESET" "$MUTED" "$VERSION" "$(t "$1")" "$RESET"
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
    engine workspace "$DATA" "$LANGUAGE_OS" "$@"
}

# Session events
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

# Notes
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

# Tasks and focus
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

# Recovery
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
            4) system_check ;;
            q) return ;;
        esac
        pause_ui
    done
}

# iStore and applications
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
    if score=$(engine pulse "$best" "$LANGUAGE_OS" 3>&1 >&2); then
        printf '  %s  %s\n' "$(t 'Score|Рахунок')" "$score"
        if (( score > best )); then
            workspace score "$score"
        fi
    fi
    pause_ui
}

# Desktop and BIOS
desktop() {
    local pins shortcuts summary left timer
    while :; do
        shortcuts=()
        if summary=$(workspace dashboard); then
            IFS='|' read -r left pins timer <<< "$summary"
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
            6 "Tasks  ($left open)|Завдання  ($left відкрито)" 7 "$timer" \
            "${shortcuts[@]}" b 'BIOS  /  Settings|BIOS  /  Налаштування' \
            q 'Sign out|Вийти' || return
        case $CHOICE in
            1) notes ;;
            2) logs ;;
            3) play_pulse ;;
            4) recovery ;;
            5) store ;;
            6) tasks ;;
            7) focus_timer ;;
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
    engine change "$DATA" "$LANGUAGE_OS" &&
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

# Entry point
case ${1:-} in
    --help|-h)
        echo "Usage: ControlOS.command [--version|--check|--bios|--recovery|--notes|--store|--snake|--password|--logs|--monitor|--files|--calc|--tasks|--focus]"
        echo "       ControlOS.command --install PATH"
        echo "CONTROL_OS_HOME=/absolute/data/path   CONTROL_OS_LANG=uk|en   NO_COLOR=1"
        exit 0 ;;
    --version|-v) echo "ControlOS $VERSION"; exit 0 ;;
    --check) system_check; exit $? ;;
    --install)
        if [[ $# != 2 || -z $2 ]]; then echo "Usage: ControlOS.command --install PATH" >&2; exit 2; fi
        system_check && engine install "$0" "$2"
        exit $? ;;
    ''|--bios|--recovery|--notes|--store|--snake|--password|--logs|--monitor|--files|--calc|--tasks|--focus) ;;
    *) echo "Unknown option. Try --help." >&2; exit 2 ;;
esac
system_check || exit 1
DATA=${CONTROL_OS_HOME:-${HOME:?Missing HOME}/.controlos}
init_ui
trap 'exit 130' INT
trap 'exit 143' TERM HUP
screen 'Sign in|Вхід'
if ! engine login "$DATA" "$LANGUAGE_OS"; then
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
