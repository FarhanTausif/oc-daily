# Contributing

## Setup

Requirements: `bash`, `sqlite3`, `awk`, plus `shellcheck` for linting.

```bash
git clone https://github.com/FarhanTausif/oc-daily.git
cd oc-daily
./bin/oc-daily --help          # runs straight from the checkout; no install needed
```

Ubuntu/Debian: `sudo apt install shellcheck sqlite3`. macOS: `brew install shellcheck` (sqlite3 is preinstalled). Optional for awk coverage: `mawk` and `gawk`.

## Run against safe data

Never point experiments at your real OpenCode DB while changing parsing code. Use a fixture DB:

```bash
tests/fixtures/make-db.sh v2-basic /tmp/oc-test.db      # available after PLAN P1-01
OPENCODE_DB=/tmp/oc-test.db NO_COLOR=1 ./bin/oc-daily 5
OPENCODE_DB=/tmp/oc-test.db ./bin/oc-daily -p
```

Reading your real DB is fine for inspection: `sqlite3 -readonly ~/.local/share/opencode/opencode.db ".schema session_message"`.

Test installers in a throwaway HOME:

```bash
T="$(mktemp -d)"; HOME="$T" ./install.sh && HOME="$T" "$T/.local/bin/oc-daily" --version; HOME="$T" ./uninstall.sh
```

## Checks

```bash
make lint      # shellcheck -x bin/oc-daily lib/queries.sh install.sh uninstall.sh (+ tests/*.sh once added)
make test      # fixture-based end-to-end tests (PLAN P1-01)
make check     # lint + test, same as CI (PLAN P1-02)
```

CI (`.github/workflows/ci.yml`) must stay equivalent to `make check`. A PR that changes one without the other is incomplete.

## Code style

- Bash 3.2-compatible, `set -euo pipefail`, quote all expansions, no new ShellCheck suppressions without a comment explaining why.
- Awk must run on mawk, gawk, and BSD awk. Do not pad strings that contain ANSI codes or multibyte characters with `printf "%-Ns"`.
- Validate every value before it is interpolated into SQL.
- Small, single-purpose commits. Prefix with the PLAN id: `P1-03: validate N and date args`.

## Pull requests

1. Pick an unchecked task in `PLAN.md`; keep the PR to that task.
2. Add or update fixtures and tests for each **Accept** bullet.
3. Update `--help`, README (Usage, Configuration), and `CHANGELOG.md` under `[Unreleased]` when behavior changes.
4. `make check` passes locally.
5. Fill in the PR template from `/ship` (What, Why, Verification, Risk/compat, PLAN ids).

## Working with OpenCode in this repo

| Tool | Use |
| --- | --- |
| `AGENTS.md` | Loaded automatically; rules and verify commands |
| Skill `cli-feature-builder` | Flags, rendering, tests |
| Skill `parser-schema-guard` | Anything that reads the DB or JSON fields |
| Skill `release-packager` | Version bump, CHANGELOG, tag instructions |
| `@reviewer` | Read-only review of the current diff |
| `/test [focus]` | Lint + tests, concise failures |
| `/ship` | Gate, review, tick PLAN.md, draft the PR text |

Restart OpenCode after editing `opencode.json`, agents, or skills; commands reload automatically.
