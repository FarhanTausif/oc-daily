# oc-daily

[![CI / CD](https://github.com/FarhanTausif/oc-daily/actions/workflows/ci.yml/badge.svg)](https://github.com/FarhanTausif/oc-daily/actions/workflows/ci.yml)

A zero-dependency CLI & live TUI monitor for **OpenCode v2** that visualizes your daily API request counts, prompt-by-prompt request increments, and cached vs. uncached token usage directly from OpenCode's local SQLite database.

## Features

- **Daily Quota Overview (`oc-daily`):** Track daily API round-trips (`requests`), estimated daily capacity bars, total tokens (`total_M`), and fresh uncached tokens (`uncached_K`) per model.
- **Prompt-by-Prompt Request Spike Analyzer (`oc-daily -p`):** Inspect how many API requests each prompt consumed (`+requests`) alongside your cumulative daily progress (`cum.`).
- **Built-in Live TUI Watcher (`oc-daily -w`):** Flicker-free alternate-screen live dashboard (`q` or `Ctrl+C` to exit) with no external `watch` flags needed.
- **Zero Runtime Dependencies:** Uses only `bash`, `sqlite3`, and `awk`.
- **Full Unicode & Terminal Awareness:** Correct alignment with CJK, emoji, and combining marks; responsive layouts at any terminal width.
- **Flexible Output Control:** `--color auto|always|never`, `--ascii`, `--wide` for scripting and non-TTY use.

## Example Output

### Prompt-by-Prompt View (`oc-daily -p`)
```text
#   time     prompt                            +requests  spike (20=max)             cum.  daily_est_reqs (~300)     total_M
--- -------- --------------------------------  ---------  ----------------------  -------  ------------------------  -------
1   13:03:58 1. see, here in this e                   +3  |███░░░░░░░░░░░░░░░░░|        3  |░░░░░░░░░░░░░░░░░░░░|       0.19
2   13:20:22 plan looks good  confirmations:          +2  |██░░░░░░░░░░░░░░░░░░|        5  |░░░░░░░░░░░░░░░░░░░░|       0.17
3   13:22:34 build                                   +58  |████████████████████|       63  |████░░░░░░░░░░░░░░░░|       7.55
```

### Daily Summary View (`oc-daily 5`)
```text
day         model                               requests  daily_est_reqs (~300/day)    est%  total_M  uncached_K
----------  ----------------------------------  --------  --------------------------  -----  -------  ----------
2026-12-17  deepseek-v4.1-flash-free                 257  |█████████████████░░░|        86%    31.28      1979.6
2026-12-15  deepseek-v4.1-flash-free                 306  |████████████████████|       102%    36.68      1997.1
```

### Compact Layout (80 columns)
```text
day         model                               requests   est%  total_M  uncached_K
----------  ----------------------------------  --------  -----  -------  ----------
2026-12-17  deepseek-v4.1-flash-free                 257     86%    31.28      1979.6
```

## Requirements

- **OpenCode v2 (`>= 2.0.0`):** `oc-daily` queries OpenCode v2's `session_message` SQLite schema stored at `~/.local/share/opencode/opencode.db`.
  - *Note on OpenCode v1:* Earlier v1 releases used a legacy `message` table (or flat JSON files) with a different JSON token structure and are not supported. Run `opencode --version` to verify you are on v2, or check your database tables with:
    ```bash
    sqlite3 ~/.local/share/opencode/opencode.db ".tables"
    ```
    You should see `session_message` and `session_v2` in the output.
- **`sqlite3`:** Required to read the local database (`sudo apt install sqlite3` on Ubuntu/Debian; pre-installed on macOS).

## Installation

### Quick Install (`curl | bash`)
```bash
curl -fsSL https://raw.githubusercontent.com/FarhanTausif/oc-daily/main/install.sh | bash
```

### Manual Install
```bash
git clone https://github.com/FarhanTausif/oc-daily.git
cd oc-daily
./install.sh
```

### Uninstall
```bash
curl -fsSL https://raw.githubusercontent.com/FarhanTausif/oc-daily/main/uninstall.sh | bash
```

## Usage

```bash
oc-daily                  # Show last 30 day-by-model summary rows
oc-daily 7                # Show last 7 rows
oc-daily -p               # Show today's prompt-by-prompt request increments
oc-daily -p 2026-12-17    # Show prompt breakdown for a specific date
oc-daily -w               # Live TUI monitor (daily overview, 2s refresh)
oc-daily -w -p            # Live TUI monitor (prompt-by-prompt view)
oc-daily -w 5 -p          # Live TUI monitor with 5-second refresh
oc-daily --wide           # Show full model identifiers without truncation
oc-daily --color never    # Disable ANSI colors (same as NO_COLOR=1)
oc-daily --ascii          # Use ASCII-only bars (# and .)
```

## Configuration

| Variable | Default | Description |
| :--- | :--- | :--- |
| `OPENCODE_DAILY_LIMIT` | `300` | Estimated daily request reference for 100% bar scaling |
| `OPENCODE_DB` | `~/.local/share/opencode/opencode.db` | Path to OpenCode's SQLite database |
| `NO_COLOR` | *(unset)* | Set `NO_COLOR=1` to disable ANSI track styling (same as `--color never`) |
| `TERM` | *(auto)* | Non-UTF-8 locales (e.g., `C`, `POSIX`) automatically enable `--ascii` mode |
| `COLUMNS` | *(auto)* | Override terminal width for column layout (also uses `tput cols`) |

### Color Control

| Flag | Behavior |
| :--- | :--- |
| `--color auto` | Color when stdout is a TTY and `NO_COLOR` unset (default) |
| `--color always` | Always emit ANSI color codes |
| `--color never` | Never emit ANSI color codes |

### ASCII Mode

| Flag | Behavior |
| :--- | :--- |
| `--ascii` | Use `#`/`.` for bars and `...` for truncation |
| *(auto)* | Enabled automatically when locale is not UTF-8 |

## Exit Codes

| Code | Meaning |
| :--- | :--- |
| `0` | Success (including "no data" empty states) |
| `1` | Environment error (missing `sqlite3`, DB not found, unsupported schema) |
| `2` | Usage error (invalid flag, invalid argument, non-interactive watch mode) |

## Troubleshooting

- **Legacy v1 database:** `oc-daily` exits with code 1 and suggests upgrading to OpenCode v2.
- **Missing `sqlite3`:** Install via package manager.
- **Locked database:** Watch mode shows `last update failed` and retries; one-shot mode exits 1.
- **Misaligned output:** Ensure terminal uses UTF-8 locale; try `--ascii` or `--color never`.
- **Non-interactive watch:** `oc-daily -w` requires a TTY; use `script -c "oc-daily -w" /dev/null` in CI if needed.

## License

MIT