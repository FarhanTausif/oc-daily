# Architecture

`oc-daily` is a read-only reporting tool. It never writes to OpenCode's database and has no daemon; every render is a fresh query.

## Data flow

```
 ~/.local/share/opencode/opencode.db           (OPENCODE_DB overrides)
              │  sqlite3 -tabs -header  (read-only)
              ▼
   lib/queries.sh ── query_daily / query_prompts
              │  TSV on stdout: line 1 = header, then one row per record
              ▼
   awk -F'\t' -f lib/render.awk  -v mode=daily|prompts -v cap=N -v c_fill/c_track/rst=ANSI
              │  aligned table with 20-cell Unicode bars
              ▼
   stdout            or        watch loop (bin/oc-daily -w): alternate screen,
                               redraw every INTERVAL s, `q`/Ctrl+C to quit
```

## Components

| File | Responsibility | Notes |
| --- | --- | --- |
| `bin/oc-daily` | Resolve symlink → `ROOT_DIR`, parse args, preflight (`sqlite3`, DB file), pick colors, call `render_once`, run the watch loop | `VERSION` defined here only. Sources `lib/queries.sh`. |
| `lib/queries.sh` | SQL for the two views | Interpolates `$limit` and `$target_day`; callers must validate first. |
| `lib/render.awk` | Header, rows, `paint_bar`, truncation | `NR == 1` prints the header and skips the TSV header row. |
| `install.sh` | Local copy (when run from a checkout) or tarball download of a branch | Installs to `~/.local/share/oc-daily`, symlinks `~/.local/bin/oc-daily`. Copies `bin` and `lib` only. |
| `.github/workflows/ci.yml` | ShellCheck, install + e2e against a synthetic DB, tag-triggered release tarball | Tarball: `bin lib install.sh uninstall.sh README.md LICENSE`. |

## Views

**Daily (`oc-daily [N]`)** — one row per `(day, model)`, newest day first, then most requests. `requests` is `COUNT(*)` of `assistant` rows (model round-trips). `total_M` sums input + output + reasoning + cache read + cache write, in millions. `uncached_K` sums input + output + reasoning, in thousands. `est%` is `requests / OPENCODE_DAILY_LIMIT`.

**Prompts (`oc-daily -p [DAY]`)** — messages are tagged with `prompt_group`, a running count of `user` rows per session ordered by `seq`. Each group is one prompt: `+requests` = assistant rows in the group, `cum.` = running total over the day, `total_M` = tokens as above. Groups with no assistant rows are dropped.

**Watch (`-w [SECONDS]`)** — `tput smcup`/`rmcup`, hidden cursor, cleanup on `EXIT INT TERM`; each tick re-renders into a variable, clears the screen, prints a status line and the table, then `read -t INTERVAL -n 1` doubles as sleep and key listener.

## Schema contract (OpenCode v2)

Verify against the live DB with the `parser-schema-guard` skill and update this table when you do.

| Table | Column | Used for |
| --- | --- | --- |
| `session_message` | `session_id`, `seq`, `type` (`user`/`assistant`), `time_created` (epoch ms), `data` (JSON) | grouping, ordering, day bucketing |
| `session_message.data` (assistant) | `$.model.id`, `$.tokens.input`, `.output`, `.reasoning`, `.cache.read`, `.cache.write` | model and token metrics |
| `session_message.data` (user) | `$.text` | prompt label (first 32 characters) |

Detection: v2 has `session_message` and `session_v2`. v1 used a `message` table or flat JSON files and is unsupported (documented in README).

Fields not yet verified, to be recorded here when inspected: provider id next to `model.id`, any cost field, error/abort markers, titles in `session_v2`.

## Rendering rules and known edge cases

| Case | Today | Target (PLAN) |
| --- | --- | --- |
| Color vs `NO_COLOR` alignment | ANSI codes count toward `%-26s` padding, so colored rows can lose padding that plain rows get | P1-06 |
| mawk vs gawk | mawk pads/truncates by bytes; gawk by characters in UTF-8; neither by display cells | P1-06, P1-07 |
| CJK / emoji in prompts | Wide glyphs take 2 cells; columns shift right | P1-07 |
| Long model ids (OpenRouter-style `vendor/name-120b-a12b:free`, GLM, Nemotron) | Cut at 33 bytes with a trailing `.`; may split a UTF-8 sequence | P1-08, P1-09 |
| Narrow terminals | Fixed ~120-column layout; wraps below that | P1-08 |
| `LANG=C` / non-UTF-8 terminals | Block characters render as garbage | P1-09b (`--ascii`) |
| NULL model / attachment-only prompt | Empty cell | P1-10 |
| Zero rows | Blank output (awk never sees a header) | P1-05 |
| Invalid args | `5abc` passes the numeric arm and reaches SQL | P1-03 |
| Two prompts in the same second | `cum.` ties because the window orders by a seconds-resolution string | P1-11 |
| Writer holds a lock during `-w` | `set -e` aborts the monitor on the first sqlite error | P1-12 |

## Install layout

```
~/.local/share/oc-daily/{bin,lib}/        copied by install.sh
~/.local/bin/oc-daily  →  ~/.local/share/oc-daily/bin/oc-daily   (symlink; resolved in bin/oc-daily via readlink loop)
```

## Portability baseline

Bash ≥ 3.2, any POSIX awk (mawk, gawk, BSD awk), sqlite3 ≥ 3.25 (window functions) with JSON functions, Linux and macOS.

## Design principles

1. Zero runtime dependencies beyond bash, sqlite3, awk.
2. Read-only against OpenCode's data.
3. SQL decides what to count; awk decides how it looks; bash glues and validates.
4. Every user-visible behavior has a fixture-backed test; every parser change has a fixture variant.
