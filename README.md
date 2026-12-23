# 🧠 ControlOS – The Terminal Operating System

[Download ControlOS 2.0](https://github.com/powerclub91-eng/ControlOS/releases/tag/v2.0.0) · [Contributors](https://github.com/powerclub91-eng/ControlOS/graphs/contributors)

A miniature terminal desktop built in Bash, with Python standard-library helpers for profiles, data storage and a real-time game. ControlOS simulates a computer inside your terminal. Signing out closes the app and leaves the host running.

```text
  ◈  ControlOS   2.0   /   Desktop
  ────────────────────────────────────

   ▸ 1  Notes
     2  Activity log
     3  Snake+  /  Pulse
     4  Recovery
     5  iStore  /  Apps
     6  Tasks  (2 open)
     7  Focus timer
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
- **Завдання** відкриваються клавішею `6`. Створюйте справи, позначайте виконані або повертайте їх у список. Перед очищенням виконаних завдань створюється копія.
- **Таймер** відкривається клавішею `7`. Виберіть 25 хвилин роботи, 5 хвилин перерви або власний час від 1 до 180 хвилин. Натисніть `p` для паузи або продовження, `s` для зупинки. Таймер відлічує час і після виходу.
- **Експорт** через «Нотатки» → `7` зберігає текстовий файл у `~/.controlos/exports/`. Кожен експорт створює окремий файл.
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
| 6 | Add tasks, mark them done, reopen them or clear completed items. |
| 7 | Start a focus session, pause or resume it and check the remaining time. |
| b | View system information, change the password or switch languages. |

**Tasks** keeps each task number stable as completed items move to the bottom. Select 3 and enter the number to toggle completion. Select 4 and type `CLEAR` to remove finished items after a backup.

**Focus** has 25-minute and 5-minute presets and accepts 1–180 minutes. Press `p` to pause or resume, `s` to stop and `q` to return without stopping. The timer stores a deadline, so the clock keeps running between sessions. The timer view updates every second. Other screens show the time on entry. There are no background notifications.

**Export** via Notes → 7 writes a fresh UTF-8 text file with your notes under `exports/`. Exports remain after reset. Delete them separately when no longer needed.

**Pulse** uses a wrapping board. Press Enter to start, steer with arrows or WASD, pause with P or Space and quit with Q. Collect stars and avoid your trail. Every fourth spark is worth three points. Your best score is saved locally.

The calculator handles two decimal numbers and one of `+ - * /`, e.g. `-4 * 2.5`. Monitor shows host information and disk usage. Files lists local file sizes and backup IDs. iStore is an offline launcher for bundled apps.

## Profiles, backups and upgrades

| Path under `~/.controlos` | Contents |
| --- | --- |
| `profile.json` | Local name and salted PBKDF2-HMAC-SHA256 password verifier |
| `workspace.json` | Notes, tasks, timer, desktop pins and high score |
| `exports/` | Plain-text notes exports |
| `backups/` | Timestamped workspace snapshots and preserved damaged files |
| `system.log` | Session and operation events |

This login is part of a simulation. Anyone with access to your host account can read or change the data. Notes and snapshots are plain text. Deleting a note leaves its previous contents in backups. Backups exclude the password verifier and logs. Keep an independent copy of the data folder to recover from disk loss.

- **Upgrade from v1** by extracting a fresh copy into a separate folder. Create a profile, then choose Notes → Import and type `IMPORT`. It reads `~/ControlOS_Settings/user_notes.txt` once per request, skips duplicates and leaves the source alone. Legacy account files are ignored.
- **Restore** via `bash boot.command --recovery`. Select 2, enter a backup number (newest first) and type `RESTORE`. The app validates the selected snapshot and preserves the current workspace before replacing it. A malformed current file is saved with a `.damaged` extension.
- **Reset** requires `RESET` and clears notes, tasks, the timer, shortcuts and scores after a successful backup. It keeps the account. To try a fresh profile without affecting other data, set `CONTROL_OS_HOME` to a new absolute directory.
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
bash boot.command --tasks
bash boot.command --focus
NO_COLOR=1 CONTROL_OS_LANG=en bash boot.command --bios
python3 -B -m unittest discover -s tests -v
```

Legacy launchers forward to `boot.command`. The Bash menus live under `lib/`. Python helpers handle the account, workspace and game. Update `boot.check` and `package.files` when adding a runtime module. Tests create disposable home directories and accept `TEST_BASH` to select a Bash executable.

## Contributors

- [Arsenii](https://github.com/powerclub91-eng) created ControlOS and maintains the project.
- [Codex](https://github.com/codex), OpenAI’s coding agent, contributed to the 2.0 desktop, apps, recovery tools and automated tests.
