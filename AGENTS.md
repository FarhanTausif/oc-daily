# oc-daily agent rules

Zero-dependency Bash CLI/TUI that reads OpenCode v2's SQLite DB and prints daily / per-prompt usage tables.
Runtime deps are `bash`, `sqlite3`, `awk` only. Do not add others (no jq, python, node, gawk-only features).

## Layout
- `bin/oc-daily` — entrypoint: arg parsing, preflight, watch loop. `VERSION` lives here (single source).
- `lib/queries.sh` — SQL (`query_daily`, `query_prompts`). Emits TSV, first line is a header row.
- `lib/render.awk` — TSV → aligned table + 20-cell bars. `-v mode=daily|prompts`.
- `install.sh` / `uninstall.sh` — copy `bin lib` to `~/.local/share/oc-daily`, symlink `~/.local/bin/oc-daily`.
- `.github/workflows/ci.yml` — shellcheck, install + e2e on a synthetic DB, tag → GitHub release.
- `PLAN.md` roadmap · `docs/ARCHITECTURE.md` data flow + schema contract · `docs/CONTRIBUTING.md` dev workflow.

## Verify before saying "done"
1. `make lint` (= shellcheck -x on all shell files).
2. `make test` (fixture-based; exists after PLAN P1-01. Until then run the e2e block from `ci.yml` by hand in a sandbox `HOME`).
3. Run the affected view with `NO_COLOR=1` and again with color; check alignment at 80 and 120 columns.

## Code standards
- Bash 3.2-compatible (macOS default): no associative arrays, `mapfile`, `${v,,}`, `date -d`, `mktemp --suffix`, `sed -i`.
- Keep `set -euo pipefail`; quote everything; ShellCheck must stay clean with no new blanket `disable`.
- Awk must run on mawk, gawk and BSD awk. Never rely on `printf "%-Ns"` for strings containing ANSI codes or multibyte characters.
- Any value interpolated into SQL must be validated first (`^[0-9]+$`, `^[0-9]{4}-[0-9]{2}-[0-9]{2}$`, escaped LIKE).
- Treat the OpenCode DB as read-only. Never run non-`-readonly` sqlite3 against `~/.local/share/opencode/opencode.db`.
- Tests and install checks use a temp `HOME` and a synthetic DB. Never touch the real `~/.local`.
- Changing TSV column order/count means updating `queries.sh` and `render.awk` together.
- Every user-visible flag change updates `--help`, README Usage, and PLAN.md in the same change.

## Token discipline
- Work one PLAN.md task per session. Start with the first unchecked task unless told otherwise.
- `grep`/glob first, then `view` with a line range. Files are small; do not re-read after a successful edit.
- Batch edits: one multi-hunk edit per file. No full-file rewrites of existing files; new files may be written whole.
- Pipe tool output through `tail`/`head`; report only failures with `file:line`.
- Load a skill only when the task matches it. Do not paste skill text back into the chat.

## Skills, agent, commands
- Skills: `cli-feature-builder` (flags/rendering/tests), `parser-schema-guard` (DB/JSON parsing), `release-packager` (version/CHANGELOG/tag).
- `@reviewer` — read-only pre-PR review. Run it before `/ship`.
- `/test [focus]` — lint + tests, concise failures. `/ship` — verify, tick PLAN.md, draft PR text.

## Never
- Commit, tag, push, or run `install.sh`/`uninstall.sh` against the real HOME without being asked.
- Invent prices, limits, or DB fields. Inspect the real schema read-only or cite an official source with a date.
