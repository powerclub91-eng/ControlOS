"""Transactional notes, shortcuts, scores and local recovery snapshots."""
from datetime import datetime
from pathlib import Path
import re
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from planner import change_tasks, change_timer, export_notes, show_tasks, timer_label, valid_plan
from storage import clean, locked, private_directory, read_json, save_json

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


if __name__ == "__main__":
    try:
        data = Path(sys.argv[1])
        with locked(data):
            run(data, *sys.argv[2:])
    except (ValueError, OSError, RecursionError) as error:
        sys.exit(f"ControlOS: {error}")
