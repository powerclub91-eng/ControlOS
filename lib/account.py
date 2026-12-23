"""One simulated local account. Never evaluate a profile as shell code."""
import getpass
import hashlib
import hmac
import os
from pathlib import Path
import secrets
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from storage import clean, locked, private_directory, read_json, save_json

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
    if command == "check":
        return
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


if __name__ == "__main__":
    try:
        account(sys.argv[1], Path(sys.argv[2]), *sys.argv[3:])
    except (EOFError, KeyboardInterrupt):
        raise SystemExit(1)
    except (ValueError, KeyError, TypeError, OSError, RecursionError) as error:
        sys.exit(f"ControlOS: {error}")
