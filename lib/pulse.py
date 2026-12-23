"""Pulse — collect sparks on a wrapping grid. Every fourth spark is gold."""
import curses
import os
import random
import sys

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


if __name__ == "__main__":
    try:
        score = curses.wrapper(play, int(sys.argv[1]), sys.argv[2] == "uk")
        os.write(3, str(score).encode("ascii"))
    except curses.error:
        sys.exit("Pulse requires a terminal with curses support.")
