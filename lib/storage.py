"""Private files shared by the account and workspace commands."""
import fcntl
import json
import os
import tempfile
from contextlib import contextmanager
from pathlib import Path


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
