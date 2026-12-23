"""Offline task list and a wall-clock focus timer. No background process."""
from datetime import datetime
import sys
import time

from storage import clean, private_directory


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
