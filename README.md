# ControlOS 2.0

A miniature terminal desktop built in Bash, with Python standard-library helpers for profiles, data storage and a real-time game. ControlOS simulates a computer inside your terminal. Signing out closes the app and leaves the host running.

```text
  ◈  ControlOS   2.0   /   Desktop
  ────────────────────────────────────

   ▸ 1  Notes
     2  Activity log
     3  Snake+  /  Pulse
     4  Recovery
     5  iStore  /  Apps
     b  BIOS  /  Settings
     q  Sign out

  ↑ ↓  Enter  or shortcut
```

## Quick start

Use a UTF-8 terminal with Bash 3.2+ and Python 3.9+ including curses. The app uses standard Unix commands including awk, df and uptime. Run these commands in a checkout or an extracted release.

```bash
bash boot.command --check
bash boot.command
```

Create a local name and a new password of at least eight characters. Avoid reusing a password from another service. On later launches you sign in with that password. No administrator access, package installation or network connection is needed to run the app once the prerequisites are installed.

## Українською

Відкрийте Термінал у папці ControlOS. Для запуску потрібні Bash 3.2+ і Python 3.9+ з модулем curses.

```bash
CONTROL_OS_LANG=uk bash boot.command
```

Під час першого запуску створіть ім’я та окремий пароль від восьми символів. Стрілками виберіть пункт і натисніть Enter або скористайтеся клавішею ліворуч від назви. Клавіша `q` повертає назад, а на робочому столі завершує сеанс. Мову можна змінити на час сеансу через `b` → `4`.

- **Нотатки** підтримують пошук, видалення окремих записів та імпорт із попередньої версії. Для імпорту відкрийте `1` → `4` і введіть `IMPORT`.
- **iStore** запускає вбудовані програми. Клавіші `c`, `m` і `f` додають або прибирають ярлики на робочому столі.
- **Відновлення** доступне через `4`. Створіть копію клавішею `1` або виберіть `2`, номер копії й введіть `RESTORE`. Перед заміною даних система зберігає попередній стан.
- **Snake+** починається з Enter. Керуйте стрілками або WASD, натисніть `p` для паузи, `q` для виходу.

Дані зберігаються в `~/.controlos`. Нотатки та копії не зашифровані. Старі паролі не імпортуються.

## Desktop guide

Use ↑ ↓ and Enter or press a shortcut. In plain mode, enter one choice per line. Press `q` to go back or sign out. Choose **BIOS → 4** to switch languages until the session ends.

| Shortcut | Action |
| --- | --- |
| 1 | Write, find, import and remove notes. Search ignores case. |
| 2 | Read the last 20 session log entries. |
| 3 | Play Pulse in a terminal at least 36 columns wide and 18 rows high. |
| 4 | Back up, restore or reset the workspace and run system checks. |
| 5 | Open built-in apps or toggle desktop pins with c, m and f. |
| b | View system information, change the password or switch languages. |

**Pulse** uses a wrapping board. Press Enter to start, steer with arrows or WASD, pause with P or Space and quit with Q. Collect stars and avoid your trail. Every fourth spark is worth three points. Your best score is saved locally.

The calculator handles two decimal numbers and one of `+ - * /`, e.g. `-4 * 2.5`. Monitor shows host information and disk usage. Files lists local file sizes and backup IDs. iStore is an offline launcher for bundled apps.

## Profiles, backups and upgrades

| Path under `~/.controlos` | Contents |
| --- | --- |
| `profile.json` | Local name and salted PBKDF2-HMAC-SHA256 password verifier |
| `workspace.json` | Notes, desktop pins and high score |
| `backups/` | Timestamped workspace snapshots and preserved damaged files |
| `system.log` | Session and operation events |

This login is part of a simulation. Anyone with access to your host account can read or change the data. Notes and snapshots are plain text. Deleting a note leaves its previous contents in backups. Backups exclude the password verifier and logs. Keep an independent copy of the data folder to recover from disk loss.

- **Upgrade from v1** by extracting a fresh copy into a separate folder. Create a profile, then choose Notes → Import and type `IMPORT`. It reads `~/ControlOS_Settings/user_notes.txt` once per request, skips duplicates and leaves the source alone. Legacy account files are ignored.
- **Restore** via `bash boot.command --recovery`. Select 2, enter a backup number (newest first) and type `RESTORE`. The app validates the selected snapshot and preserves the current workspace before replacing it. A malformed current file is saved with a `.damaged` extension.
- **Reset** requires `RESET` and clears notes, shortcuts and scores after a successful backup. It keeps the account. To try a fresh profile without affecting other data, set `CONTROL_OS_HOME` to a new absolute directory.
- **Repair code** by running `bash boot.command --check` and replacing the program folder from a trusted distribution. The check tests required files and syntax. It does not verify authenticity.

## Optional installation

Run directly from the extracted folder, or copy the distribution into a new directory. The installer refuses an existing destination. On macOS it can also mount a trusted ControlOS 2.0 image containing the distribution at its root.

```bash
bash installer.command . "$HOME/ControlOS"
bash "$HOME/ControlOS/boot.command"
```

## Development

```bash
bash boot.command --help
NO_COLOR=1 CONTROL_OS_LANG=en bash boot.command --bios
python3 -B -m unittest discover -s tests -v
```

Legacy launchers forward to `boot.command`. The Bash menus live under `lib/`. Python helpers handle the account, workspace and game. Update `boot.check` and `package.files` when adding a runtime module. Tests create disposable home directories and accept `TEST_BASH` to select a Bash executable.
