"""Run with python3 -m unittest discover -s tests. Never use real profile data."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from unittest.mock import patch

APP = Path(__file__).resolve().parents[1] / "ControlOS.command"
# Unit-test the embedded Python directly without importing from sibling files.
source = APP.read_text(encoding="utf-8").split("<<'CONTROL_OS_PYTHON'\n", 1)[1]
source = source.split("\nCONTROL_OS_PYTHON\n", 1)[0]
engine = {"__name__": "controlos"}
exec(compile(source, str(APP), "exec"), engine)
Trail, WIDTH = engine["Trail"], engine["WIDTH"]
change_timer, timer_label = engine["change_timer"], engine["timer_label"]

BASH = os.environ.get("TEST_BASH", "/bin/bash")
PASSWORD = "sample-password"
NEW = f"Іра\n{PASSWORD}\n{PASSWORD}\n"


class ControlOS(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="test controlos ")
        self.addCleanup(temp.cleanup)
        self.home = Path(temp.name)
        self.data = self.home / ".controlos"
        self.profile = self.data / "profile.json"
        self.workspace = self.data / "workspace.json"
        self.env = dict(os.environ, HOME=str(self.home), CONTROL_OS_LANG="en",
                        CONTROL_OS_HOME=str(self.data), TERM="dumb")

    def invoke(self, text="", *args, script=APP, success=True):
        result = subprocess.run([BASH, str(script), *args], input=text,
                                text=True, cwd=self.home, env=self.env,
                                timeout=20, capture_output=True)
        output = result.stdout + result.stderr
        self.assertEqual(result.returncode == 0, success, output)
        self.assertNotIn("Traceback", output)
        self.assertNotIn("\033", output)
        return output

    def state(self):
        return json.loads(self.workspace.read_text())

    def test_read_only_check(self):
        self.assertIn("passed", self.invoke("", "--check"))
        self.assertFalse(self.data.exists())
        self.invoke("", "--unknown", success=False)

    def test_isolated_file_and_rename(self):
        folder = self.home / "Тест 2.1"
        folder.mkdir()
        single = folder / "My desktop.command"
        shutil.copyfile(APP, single)
        single.chmod(0o400)
        self.assertEqual(self.invoke("", "--version", script=single).strip(), "ControlOS 2.1")
        self.invoke(NEW + "1\n2\nHello\nq\n6\n2\nShip\nq\nq\n", script=single)
        self.assertEqual(self.state()["tasks"][0]["title"], "Ship")
        self.assertIn("Hello", self.invoke(PASSWORD + "\n1\nq\n", "--notes", script=single))
        self.assertEqual(list(folder.iterdir()), [single])
        self.assertEqual(single.read_bytes(), APP.read_bytes())

    def test_install_only_one_file(self):
        folder = self.home / "fresh install"
        folder.mkdir()
        self.invoke("", "--install", str(folder))
        single = folder / APP.name
        self.assertEqual(list(folder.iterdir()), [single])
        self.assertTrue(os.access(single, os.X_OK))
        self.assertEqual(single.read_bytes(), APP.read_bytes())
        self.invoke("", "--check", script=single)
        self.invoke("", "--install", str(folder), success=False)
        self.assertFalse(self.data.exists())

    def test_no_overwrite_on_install(self):
        target = self.home / "existing"
        target.write_text("keep")
        link = self.home / "link"
        link.symlink_to(target)
        for path in target, link, self.home / "missing" / "file":
            self.invoke("", "--install", str(path), success=False)
        self.assertEqual(target.read_text(), "keep")
        self.assertTrue(link.is_symlink())
        self.assertFalse(self.data.exists())

    def test_check_fails_on_damaged_engine_or_shell(self):
        single = self.home / "broken.command"
        original = APP.read_text(encoding="utf-8")
        for broken in (original.replace("import curses", "import ?"),
                       original.replace("desktop() {", "missing_desktop() {"),
                       original + "\nif [[\n"):
            single.write_text(broken, encoding="utf-8")
            self.invoke("", "--check", script=single, success=False)
        self.assertFalse(self.data.exists())

    def test_login_and_shortcuts(self):
        self.invoke(NEW + "q\n")
        self.assertEqual(self.data.stat().st_mode & 0o777, 0o700)
        self.assertEqual(self.profile.stat().st_mode & 0o777, 0o600)
        for path in self.data.iterdir():
            self.assertNotIn(PASSWORD, path.read_text())
        denied = self.invoke("no\nno\nno\n", "--notes", success=False)
        self.assertNotIn("All notes", denied)
        self.assertIn("Desktop", self.invoke(PASSWORD + "\n"))

    def test_bad_setup_and_eof(self):
        for attempt in ("", "\n", "name\nshort\n", "name\nlong-password\nother\n"):
            self.invoke(attempt, success=False)
            self.assertFalse(self.profile.exists())

    def test_change_password(self):
        self.invoke(NEW + "q\n")
        self.invoke(PASSWORD + "\n" + PASSWORD + "\nsecond-pass\nsecond-pass\n", "--password")
        self.invoke((PASSWORD + "\n") * 3, success=False)
        self.invoke("second-pass\nq\n")

    def test_config_not_executed(self):
        self.invoke(NEW)
        self.profile.write_text("name=$(touch unsafe)")
        self.invoke(PASSWORD + "\n", success=False)
        self.assertFalse((self.home / "unsafe").exists())

    def test_search_and_import(self):
        legacy = self.home / "ControlOS_Settings"
        legacy.mkdir()
        old = legacy / "user_notes.txt"
        old.write_text("Old note\n")
        self.env["CONTROL_OS_LANG"] = "uk"
        output = self.invoke(NEW + "2\nПривіт $(touch unsafe)\n3\nПРИВІТ\n"
                             "4\nIMPORT\n4\nIMPORT\n5\nno\nq\n", "--notes")
        self.assertIn("Нотатки", output)
        self.assertIn("Привіт $(touch unsafe)", output)
        self.assertEqual(len(self.state()["notes"]), 2)
        self.assertFalse((self.home / "unsafe").exists())
        self.assertEqual(old.read_text(), "Old note\n")

    def test_delete_one_and_preserve_snapshot(self):
        self.invoke(NEW + "2\nfirst\n2\nsecond\n6\n0\nDELETE\n6\n1\nDELETE\nq\n", "--notes")
        self.assertEqual(len(self.state()["notes"]), 1)
        self.assertIn("second", self.state()["notes"][0])
        backup, = (self.data / "backups").glob("*.json")
        self.assertEqual(len(json.loads(backup.read_text())["notes"]), 2)

    def test_backup_restore_and_reset(self):
        self.invoke(NEW + "1\n2\nkeep me\nq\n4\n3\nRESET\nq\nq\n")
        self.assertEqual(self.state()["notes"], [])
        backup, = (self.data / "backups").glob("*.json")
        self.assertNotIn("digest", backup.read_text())
        self.invoke(f"{PASSWORD}\n2\n1\nRESTORE\nq\n", "--recovery")
        self.assertIn("keep me", self.state()["notes"][0])
        self.assertEqual(len(list(backup.parent.glob("*.json"))), 2)
        self.workspace.write_bytes(b"\xffbroken")
        self.invoke(f"{PASSWORD}\n2\n2\nRESTORE\nq\n", "--recovery")
        damaged, = backup.parent.glob("*.damaged")
        self.assertEqual(damaged.read_bytes(), b"\xffbroken")
        self.assertIn("keep me", self.state()["notes"][0])

    def test_invalid_backup_and_cancel(self):
        self.invoke(NEW + "1\n2\nkeep\nq\n4\n1\nq\nq\n")
        backup, = (self.data / "backups").glob("*.json")
        backup.write_text('{"version": 1}')
        old = self.workspace.read_bytes()
        self.invoke(f"{PASSWORD}\n2\n1\nRESTORE\n2\n../profile\nRESTORE\n3\nno\nq\n",
                    "--recovery")
        self.assertEqual(self.workspace.read_bytes(), old)

    def test_failed_backup_aborts_reset(self):
        self.invoke(NEW + "2\nkeep\nq\n", "--notes")
        (self.data / "backups").symlink_to(self.home)
        previous = self.workspace.read_bytes()
        self.invoke(PASSWORD + "\n3\nRESET\nq\n", "--recovery")
        self.assertEqual(self.workspace.read_bytes(), previous)

    def test_task_ids_progress_and_restore(self):
        self.invoke(NEW + "6\n2\nalpha\n2\nbeta\n3\n1\n4\nCLEAR\nq\nq\n")
        self.assertEqual(self.state()["tasks"], [{"id": 2, "title": "beta", "done": False}])
        self.invoke(f"{PASSWORD}\n2\n1\nRESTORE\nq\n", "--recovery")
        self.assertTrue(self.state()["tasks"][0]["done"])
        output = self.invoke(f"{PASSWORD}\n3\n1\n3\n0\n2\n\n1\nq\n", "--tasks")
        self.assertIn("0/2 completed", output)
        self.assertIn("Unknown task.", output)
        self.assertFalse(self.state()["tasks"][0]["done"])
        self.assertEqual(len(self.state()["tasks"]), 2)

    def test_upgrade_and_export(self):
        self.invoke(NEW + "q\n")
        legacy = dict(version=1, notes=["Зустріч о 10:00"], best=3, pins=["calc"])
        self.workspace.write_text(json.dumps(legacy))
        self.invoke(f"{PASSWORD}\n6\n2\nPrivate task\nq\n1\n7\n7\nq\nq\n")
        files = list((self.data / "exports").glob("notes-*.txt"))
        self.assertEqual(len(files), 2)
        for export in files:
            self.assertEqual(export.read_text(), "Зустріч о 10:00\n")
            self.assertEqual(export.stat().st_mode & 0o777, 0o600)
        self.assertEqual(self.state()["version"], 2)
        self.assertEqual(self.state()["best"], 3)
        self.assertEqual(self.state()["pins"], ["calc"])

    def test_legacy_backup_restore(self):
        self.invoke(NEW + "2\none\n4\nno\nq\n", "--tasks")
        folder = self.data / "backups"
        folder.mkdir(mode=0o700)
        old = dict(version=1, notes=["legacy"], best=5, pins=[])
        (folder / "20250101-123000-000000.json").write_text(json.dumps(old))
        self.invoke(f"{PASSWORD}\n2\n1\nRESTORE\nq\n", "--recovery")
        self.assertEqual(self.state()["tasks"], [])
        self.assertEqual(self.state()["notes"], ["legacy"])

    def test_timer_shortcut_and_pause(self):
        text = self.invoke(NEW + "3\n181\n1\n2\np\nq\n", "--focus")
        self.assertIn("1–180 minutes", text)
        self.assertIn("Stop the current timer first", text)
        self.assertLess(self.state()["timer"], 0)
        output = self.invoke(f"{PASSWORD}\n7\np\ns\nq\nq\n")
        self.assertIn("Paused", output)
        self.assertEqual(self.state()["timer"], 0)

    def test_malformed_task_backup(self):
        self.invoke(NEW + "6\n2\nsave\nq\n4\n1\nq\nq\n")
        backup, = (self.data / "backups").glob("*.json")
        corrupt = self.state()
        corrupt["tasks"][0]["done"] = "yes"
        backup.write_text(json.dumps(corrupt))
        original = self.workspace.read_bytes()
        self.invoke(f"{PASSWORD}\n2\n1\nRESTORE\nq\n", "--recovery")
        self.assertEqual(self.workspace.read_bytes(), original)

    def test_store_and_calc(self):
        output = self.invoke(NEW + "5\nc\nq\nc\n-4 * 2.5\n1/0\n$(touch unsafe)\nq\nq\n")
        self.assertIn("= -10", output)
        self.assertEqual(output.count("Invalid expression"), 2)
        self.assertFalse((self.home / "unsafe").exists())
        self.assertEqual(self.state()["pins"], ["calc"])
        self.invoke(PASSWORD + "\nc\nq\n", "--store")
        self.assertEqual(self.state()["pins"], [])


class Timer(unittest.TestCase):
    @patch("time.time")
    def test_deadline_pause_resume_expiry(self, clock):
        def english(en, uk):
            return en
        clock.return_value = 10000
        timer = change_timer(0, "timer-start", "1", english)
        clock.return_value += 10
        self.assertEqual(timer_label(timer, english), "Focus 00:50")
        timer = change_timer(timer, "timer-toggle", "", english)
        clock.return_value += 600
        self.assertEqual(timer_label(timer, english), "Paused 00:50")
        timer = change_timer(timer, "timer-toggle", "", english)
        clock.return_value += 50
        self.assertEqual(timer_label(timer, english), "Time's up!")


class Pulse(unittest.TestCase):
    def test_reverse_wrap_and_collision(self):
        trail = Trail()
        trail.body = [(WIDTH - 1, 0), (WIDTH - 2, 0)]
        self.assertTrue(trail.step((-1, 0)))
        self.assertEqual(trail.body[0], (0, 0))
        trail.body = [(2, 1), (2, 2), (1, 2), (1, 1), (0, 1)]
        trail.direction = (0, -1)
        self.assertFalse(trail.step((-1, 0)))

    def test_growth_and_bonus(self):
        trail = Trail()
        for x in range(15, 19):
            trail.spark = (x, 6)
            self.assertTrue(trail.step(None))
            self.assertNotIn(trail.spark, trail.body)
        self.assertEqual(trail.score, 6)
        self.assertEqual(len(trail.body), 7)


if __name__ == "__main__":
    unittest.main()
