"""Run with python3 -m unittest discover -s tests. Never use real profile data."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "lib"))
from pulse import Trail, WIDTH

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

    def invoke(self, text="", *args, script="boot.command", success=True):
        result = subprocess.run([BASH, str(ROOT / script), *args], input=text,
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

    def test_missing_empty_and_broken_module(self):
        target = self.home / "fresh install"
        self.invoke("", str(ROOT), str(target), script="installer.command")
        self.assertFalse((target / "user.conf").exists())
        self.assertTrue(os.access(target / "boot.command", os.X_OK))
        self.invoke("", "--check", script=target / "boot.command")
        self.invoke("", str(ROOT), str(target), script="installer.command", success=False)
        file = target / "lib/notes.sh"
        original = file.read_text()
        file.unlink()
        for content in (None, "", "if [[", original):
            if content is not None:
                file.write_text(content)
            output = self.invoke("", "--check", script=target / "boot.command",
                                 success=content == original)
            if content != original:
                self.assertIn("notes.sh", output)
        self.assertFalse(self.data.exists())

    def test_invalid_install_does_not_leave_partial_target(self):
        dest = self.home / "os"
        self.invoke("", str(self.home), str(dest), script="installer.command", success=False)
        self.assertEqual(list(self.home.iterdir()), [])

    def test_login_and_shortcuts(self):
        self.invoke(NEW + "q\n")
        self.assertEqual(self.data.stat().st_mode & 0o777, 0o700)
        self.assertEqual(self.profile.stat().st_mode & 0o777, 0o600)
        for path in self.data.iterdir():
            self.assertNotIn(PASSWORD, path.read_text())
        denied = self.invoke("no\nno\nno\n", script="notes.sh", success=False)
        self.assertNotIn("All notes", denied)
        self.assertIn("Desktop", self.invoke(PASSWORD + "\n", script="os.sh"))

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

    def test_store_and_calc(self):
        output = self.invoke(NEW + "5\nc\nq\nc\n-4 * 2.5\n1/0\n$(touch unsafe)\nq\nq\n")
        self.assertIn("= -10", output)
        self.assertEqual(output.count("Invalid expression"), 2)
        self.assertFalse((self.home / "unsafe").exists())
        self.assertEqual(self.state()["pins"], ["calc"])
        self.invoke(PASSWORD + "\nc\nq\n", "--store")
        self.assertEqual(self.state()["pins"], [])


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
