# 🧠 ControlOS – The Terminal Operating System

[Download ControlOS.command (2.1)](https://github.com/powerclub91-eng/ControlOS/releases/download/v2.1.0/ControlOS.command) · [Contributors](https://github.com/powerclub91-eng/ControlOS/graphs/contributors)

ControlOS 2.1 fits the whole terminal desktop into one file. Download **ControlOS.command** and run it from any folder. The menus, apps, profile manager, backups and game are all inside. ControlOS simulates a computer inside your terminal. Signing out closes the app and leaves the host running.

```text
  ◈  ControlOS   2.1   /   Desktop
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

Use a UTF-8 terminal with Bash 3.2+ and Python 3.9+ including curses. The app uses standard Unix commands including awk, df and uptime. Open Terminal in the folder where you saved the file. No ZIP extraction or installer is needed.

```bash
bash ControlOS.command --check
bash ControlOS.command
```

Create a local name and a new password of at least eight characters. Avoid reusing a password from another service. On later launches you sign in with that password. No administrator access, package installation or network connection is needed to run the app once the prerequisites are installed.

## Українською

Завантажте лише [ControlOS.command](https://github.com/powerclub91-eng/ControlOS/releases/download/v2.1.0/ControlOS.command) і відкрийте Термінал у папці з цим файлом. Для запуску потрібні Bash 3.2+ і Python 3.9+ з модулем curses.

```bash
CONTROL_OS_LANG=uk bash ControlOS.command
```

Під час першого запуску створіть ім’я та окремий пароль від восьми символів. Стрілками виберіть пункт і натисніть Enter або скористайтеся клавішею ліворуч від назви. Клавіша `q` повертає назад, а на робочому столі завершує сеанс. Мову можна змінити на час сеансу через `b` → `4`.

- **Нотатки** підтримують пошук, видалення окремих записів та імпорт із попередньої версії. Для імпорту відкрийте `1` → `4` і введіть `IMPORT`.
- **Завдання** відкриваються клавішею `6`. Створюйте справи, позначайте виконані або повертайте їх у список. Перед очищенням виконаних завдань створюється копія.
- **Таймер** відкривається клавішею `7`. Виберіть 25 хвилин роботи, 5 хвилин перерви або власний час від 1 до 180 хвилин. Натисніть `p` для паузи або продовження, `s` для зупинки. Таймер відлічує час і після виходу.
- **Експорт** через «Нотатки» → `7` зберігає текстовий файл у `~/.controlos/exports/`. Кожен експорт створює окремий файл.
- **iStore** запускає вбудовані програми. Клавіші `c`, `m` і `f` додають або прибирають ярлики на робочому столі.
- **Відновлення** доступне через `4`. Створіть копію клавішею `1` або виберіть `2`, номер копії й введіть `RESTORE`. Перед заміною даних система зберігає попередній стан.
- **Snake+** починається з Enter. Керуйте стрілками або WASD, натисніть `p` для паузи, `q` для виходу.

Дані зберігаються в `~/.controlos`. Нотатки та копії не зашифровані. Версія 2.1 використовує профіль і дані 2.0 автоматично. Паролі з версії 1 не імпортуються.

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

- **Upgrade from 2.0** by running the new file under the same host account with the same data directory. ControlOS reuses your profile, notes, tasks, timer, pins, scores and backups. Copying the program alone to another computer leaves your data behind.
- **Upgrade from v1** by downloading the new file. Create a profile, then choose Notes → Import and type `IMPORT`. It reads `~/ControlOS_Settings/user_notes.txt` once per request, skips duplicates and leaves the source alone. Legacy account files are ignored.
- **Restore** via `bash ControlOS.command --recovery`. Select 2, enter a backup number (newest first) and type `RESTORE`. The app validates the selected snapshot and preserves the current workspace before replacing it. A malformed current file is saved with a `.damaged` extension.
- **Reset** requires `RESET` and clears notes, tasks, the timer, shortcuts and scores after a successful backup. It keeps the account. To try a fresh profile without affecting other data, set `CONTROL_OS_HOME` to a new absolute directory.
- **Repair code** by running `bash ControlOS.command --check` and replacing the single program file from a trusted release. The check tests Bash syntax, built-in functions, Python support and required tools. It does not verify authenticity.

## Optional local copy

To keep an executable copy in an existing folder, use the built-in installer. It copies only the program and refuses to overwrite an existing file.

```bash
mkdir -p "$HOME/Applications"
bash ControlOS.command --install "$HOME/Applications/ControlOS.command"
```

## Development

```bash
bash ControlOS.command --help
bash ControlOS.command --tasks
bash ControlOS.command --focus
NO_COLOR=1 CONTROL_OS_LANG=en bash ControlOS.command --bios
python3 -B -m unittest discover -s tests -v
```

The runtime source is **ControlOS.command**. Bash runs the menus and supplies the embedded Python program through standard input. The program restores the original input stream for prompts and games. There are no local module imports, extracted helper files or network downloads. The tests are optional and run in disposable home directories. Set `TEST_BASH` to select a Bash executable.

## Contributors

- [Arsenii](https://github.com/powerclub91-eng) created ControlOS and maintains the project.
- [Claude](https://github.com/claude), Anthropic’s AI assistant, helped Arsenii build the first version of ControlOS.
- [Codex](https://github.com/codex), OpenAI’s coding agent, contributed to the desktop, apps, recovery tools, single-file release and automated tests.

<details>
<summary>The original ControlOS 1.0 menu</summary>

From the [first version of the desktop](https://github.com/powerclub91-eng/ControlOS/blob/173fe034db383235d385a84ba5cd6a18703e37ea/os.sh#L37-L46).

```text
╔══════════════════════════════════════╗
║            CONTROL OS  v1.0          ║
╠══════════════════════════════════════╣
║  [1] 📝 Notes                        ║
║  [2] 🧠 Log Viewer                   ║
║  [3] 🐍 Snake+                       ║
║  [4] 🔧 Restore System               ║
║  [5] 🛒 iStore (App Center)          ║
║  [6] 💻 Exit                         ║
╚══════════════════════════════════════╝
```

</details>
