# oc-daily — Roadmap and Plan

Current release: **v0.1.0** (Bash + sqlite3 + awk; daily and per-prompt views; `-w` live monitor; ShellCheck + e2e CI; tag-triggered release tarball).
Goal: harden it, add analytics and cost tracking, then polish the TUI and distribution, in small releasable steps without adding runtime dependencies.

## How to use this plan
- Work **one task per session**, top to bottom inside a phase. Each task is sized to be one reviewable PR.
- A task is done only when every **Accept** bullet is true and covered by a test (or an explicitly stated manual check for TUI behavior). Use `/ship` to verify and tick.
- Task format: `ID` · files · **Accept** (observable behavior) · **Verify** (command).
- Release train: v0.2.0 (end of Phase 1) → v0.3.0, v0.4.0, v0.5.0 (Phase 2) → v0.6.0 … v0.9.0, then v1.0.0 (Phase 3).

## Architectural decisions

| ID | Decision | Rationale | Revisit when |
| --- | --- | --- | --- |
| AD-1 | Stay Bash + sqlite3 + awk; no jq/python/node at runtime | Install is a copy, startup is instant, matches README promise | Phase 3 exit: only if JSON/TUI needs outgrow awk |
| AD-2 | Queries emit TSV with a header row; awk renders; bash validates and orchestrates | Clear seam; each layer testable alone | A format needs nested data |
| AD-3 | All DB access is read-only (`sqlite3 -readonly`, `.timeout 2000`) | OpenCode is writing concurrently; we must never corrupt it | Never |
| AD-4 | Config file is `KEY=VALUE`, parsed line by line, never `source`d | No code execution from a config file | Never |
| AD-5 | Prices and limits are data (`share/prices.tsv`, config), each row with source URL and `as_of` date; unknown price shows `?`, never `0` | Prices change; wrong numbers are worse than blanks | Each release touching prices |
| AD-6 | Version defined once in `bin/oc-daily`; CI fails on tag ≠ `VERSION` | Prevents mismatched releases | Never |
| AD-7 | Table output may change between minors; `--format json|csv|tsv` is a stable contract with a `schema_version` | Scripts need stability, humans need polish | v1.0 freeze |
| AD-8 | Portability baseline: Bash 3.2, mawk/gawk/BSD awk, sqlite3 ≥ 3.25, Linux + macOS | macOS ships Bash 3.2; Ubuntu ships mawk | Dropping an OS |
| AD-9 | Text layout uses display width, not bytes or characters; bars are printed with `%s` plus literal spaces | Only way to be correct across awks and with ANSI/CJK | Never |
| AD-10 | Exit codes: 0 ok (including "no data"), 1 environment error (missing sqlite3/DB/schema), 2 usage error | Scriptable | v1.0 freeze |

## Definition of Done

**Per task**
- [ ] Every Accept bullet holds and has a test (fixture + assertion or golden file).
- [ ] `make lint` and `make test` pass locally and in CI (Ubuntu and macOS once P1-15 lands).
- [ ] No new runtime dependency; ShellCheck clean without new blanket disables.
- [ ] `--help`, README (Usage + Configuration), `CHANGELOG.md [Unreleased]`, and `docs/ARCHITECTURE.md` updated when behavior or schema changed.
- [ ] `@reviewer` verdict is APPROVE or only nits.
- [ ] Output verified with `NO_COLOR=1` and with color, at 80 and 120 columns, for layout-affecting changes.

**Per release**
- [ ] All tasks targeted at the release are ticked; Phase exit criteria met.
- [ ] `VERSION` bumped; CHANGELOG section dated; tag `vX.Y.Z` matches `VERSION`.
- [ ] Sandbox `install.sh` → `oc-daily --version` → `uninstall.sh` passes; tarball contents listed and complete.
- [ ] Quick-install one-liner verified from the published release in a clean environment.

---

## Phase 0 — Baseline (shipped in v0.1.0)

- [x] Daily summary per day × model: requests, daily estimate bar, `est%`, `total_M`, `uncached_K`.
- [x] Prompt-by-prompt view with `+requests`, spike bar, cumulative bar and tokens.
- [x] Built-in live monitor (`-w [SECONDS]`, `-p` combinable, `q`/Ctrl+C).
- [x] `OPENCODE_DB`, `OPENCODE_DAILY_LIMIT`, `NO_COLOR`.
- [x] `install.sh` / `uninstall.sh`; symlink-aware `ROOT_DIR` resolution.
- [x] CI: ShellCheck, install + e2e on synthetic DB, release tarball on `v*` tags.

---

## Phase 1 — Stabilization & UX (→ v0.2.0)

Theme: make the existing two views correct, aligned, safe, and tested everywhere before adding features.

### 1A. Safety net

- [ ] **P1-01 Test harness** · `tests/run.sh`, `tests/fixtures/make-db.sh`, `tests/fixtures/*.sql`, `tests/golden/`, `Makefile`
  - **Accept:**
    - The synthetic DB from `ci.yml` becomes fixture `v2-basic`, built by `make-db.sh <name> <out.db>`.
    - `tests/run.sh` runs in a temp `HOME`, sets `NO_COLOR=1`, supports `AWK=mawk|gawk`, prints one line per case and a final `N passed, M failed`, exits non-zero on any failure.
    - Cases for v0.1.0 behavior: `--version`, `--help`, `oc-daily 5` contains the model, `-p` contains the prompt text, missing DB exits 1.
    - `make test` runs it.
  - **Verify:** `make test`; temporarily break `render.awk` and see a failure.

- [ ] **P1-02 Makefile parity and CI hookup** · `Makefile`, `.github/workflows/ci.yml`
  - **Accept:**
    - `make lint` uses `shellcheck -x` and covers `bin/oc-daily lib/queries.sh install.sh uninstall.sh tests/run.sh tests/fixtures/make-db.sh`.
    - `make check` = lint + test. CI runs `make check` instead of inline duplicated commands (the install/uninstall e2e stays as its own CI step).
    - `.PHONY` includes `test check`.
  - **Verify:** `make check`; CI green on a PR.

### 1B. Correctness and input safety

- [ ] **P1-03 Validate arguments** · `bin/oc-daily`, `tests/run.sh`
  - **Accept:**
    - `oc-daily 5abc`, `oc-daily 0`, `oc-daily -w abc` → message on stderr, exit 2. (`[0-9]*` glob replaced by `^[0-9]+$`.)
    - `oc-daily -p 2026-13-45` → "Invalid date", exit 2 (checked with SQLite `date()` returning NULL, not only the regex).
    - Unknown flags still exit 2 (currently 1) with the `--help` hint.
    - No unvalidated value reaches `query_daily` or `query_prompts`.
  - **Verify:** `make test`.

- [ ] **P1-04 Preflight and safe DB access** · `bin/oc-daily`, `lib/queries.sh`
  - **Accept:**
    - Order: `sqlite3` present → DB file readable → `session_message` exists.
    - Only a legacy `message` table → one-line v1 notice pointing at README, exit 1. Other missing-table cases → "unsupported or empty database", exit 1.
    - Every query runs with `-readonly` and `-cmd ".timeout 2000"`.
    - `oc-daily` never creates or modifies the DB file (test: checksum before/after).
  - **Verify:** fixtures `v1-legacy` (has `message` only) and `v2-basic`; `make test`.

- [ ] **P1-05 Empty states** · `lib/render.awk`, `bin/oc-daily`
  - **Accept:**
    - Zero rows in daily view → `No OpenCode activity found.`; in prompts view → `No prompts on YYYY-MM-DD.`; both exit 0.
    - Watch mode shows the same message under the status line.
  - **Verify:** fixture `empty`; `make test`.

- [ ] **P1-10 Missing values** · `lib/queries.sh`, `lib/render.awk`
  - **Accept:**
    - NULL or empty model renders as `(unknown)` and groups together (SQL `COALESCE`).
    - Empty or missing prompt text renders as `(no text)`.
    - NULL token fields count as 0; rows still counted as requests.
  - **Verify:** fixtures `null-model`, `attachment-only-prompt`, `no-cache-fields`; `make test`.

- [ ] **P1-11 Prompt ordering and cumulative count** · `lib/queries.sh`
  - **Accept:**
    - Prompts are ordered by `MIN(time_created)` (ms) then `session_id`; `cum.` uses `ROW_NUMBER`-style rows, so two prompts in the same second never share a `cum.` value.
    - A prompt whose user message is before midnight but whose assistant steps run after midnight appears on the day of its first assistant step with the correct label; no blank labels.
    - Row count per day is unchanged for `v2-basic`.
  - **Verify:** fixtures `two-sessions-same-second`, `cross-midnight`; `make test`.

### 1C. Rendering and alignment

- [ ] **P1-06 ANSI-safe, awk-independent padding** · `lib/render.awk`
  - **Accept:**
    - Bars are emitted with `%s` and followed by literal spaces; no `%-Ns` on bar strings.
    - For each view: output with color, after stripping `\033\[[0-9;]*m`, equals the `NO_COLOR=1` output byte for byte.
    - Golden files match under both `AWK=mawk` and `AWK=gawk` (UTF-8 locale) for the `v2-basic` fixture.
    - Header underline widths match the data columns exactly.
  - **Verify:** `AWK=mawk make test && AWK=gawk make test`.

- [ ] **P1-07 Display-width text helper** · `lib/render.awk`
  - **Accept:**
    - New awk functions `dwidth(s)`, `trunc(s, w)`, `pad(s, w)` operate on UTF-8 code points (works on mawk byte-mode by decoding manually) and count East Asian wide and emoji code points as 2 cells and combining marks as 0.
    - Prompt column (32 cells) and model column use them; truncated text ends with `…` and never splits a sequence.
    - Fixture `wide-chars` (CJK, emoji, accented Latin, combining marks) renders with every `|` bar starting at the same column.
  - **Verify:** golden test under mawk and gawk.

- [ ] **P1-08 Terminal width awareness** · `bin/oc-daily`, `lib/render.awk`
  - **Accept:**
    - Width = `COLUMNS` env if numeric, else `tput cols`, else 100; passed to awk as `-v width=`.
    - Model column width is dynamic: min 16, max 40, fits the longest name that fits.
    - Below 100 columns, a compact layout drops the secondary bar (daily: `daily_est` bar; prompts: `cum.` bar) and keeps numbers; below 72 prints text only without bars.
    - Output lines never exceed the width.
  - **Verify:** golden tests at `COLUMNS=60,80,100,120`; line-length assertion.

- [ ] **P1-09 Long model identifiers** · `lib/render.awk`
  - **Accept:**
    - Ids like `vendor/model-name-120b-a12b:free` (OpenRouter, GLM, Nemotron style) keep the vendor prefix and variant suffix and elide the middle with `…` when too long; the full id is shown with `--wide` or in `-p` footer.
    - Two models that truncate to the same string stay distinguishable (suffix kept).
    - Daily rows sort identically to before.
  - **Verify:** fixture `long-models`; golden at 80 and 120 columns.

- [ ] **P1-09b Color and glyph control** · `bin/oc-daily`, `lib/render.awk`
  - **Accept:**
    - `--color auto|always|never` (default auto: on only when stdout is a TTY and `NO_COLOR` is unset). Piped output has no ANSI codes by default.
    - `--ascii` (and automatic when the locale is not UTF-8) uses `#` and `.` for bars and `...` for truncation.
    - Both documented in `--help` and README.
  - **Verify:** tests for piped output (no `\033`), `LC_ALL=C` run, `--ascii` golden.

### 1D. Watch mode

- [ ] **P1-12 Watch hardening** · `bin/oc-daily`
  - **Accept:**
    - A transient sqlite failure (lock, brief missing table) shows `last update failed (…)` in the status line and keeps the previous frame; the loop continues.
    - Requires an interactive stdin and stdout; otherwise exits 2 with a message (no hang).
    - `SIGWINCH` triggers an immediate redraw with the new width; cursor and alternate screen always restored on exit (test with `trap` check and exit via `q`).
    - Interval minimum 1 s; `-w 0` is rejected.
  - **Verify:** simulated lock test (`BEGIN EXCLUSIVE` in a background sqlite3 holding the DB); manual TUI smoke test recorded in the PR.

### 1E. Distribution and CI

- [ ] **P1-13 Single-source version** · `bin/oc-daily`, `scripts/check-version.sh`, `ci.yml`
  - **Accept:** On tag `vX.Y.Z`, CI fails unless `oc-daily --version` prints `oc-daily vX.Y.Z`; `scripts/check-version.sh` is ShellChecked and used by CI.
  - **Verify:** run the script with a mismatching tag locally.

- [ ] **P1-14 install.sh fixes** · `install.sh`, `uninstall.sh`, `tests/run.sh`
  - **Accept:**
    - Piped execution (`curl … | bash`) never installs from the current directory, even if it contains `bin/` and `lib/`; local mode only when `BASH_SOURCE[0]` is a real file next to `bin/` and `lib/`.
    - `OC_DAILY_REF` (branch or tag) replaces branch-only logic; `OC_DAILY_BRANCH` still works for compatibility.
    - After copy, `install.sh` verifies the installed binary runs (`--version`) and prints the PATH hint only when needed.
    - Copy list covers every runtime directory present in the tree (so P2/P3 additions ship).
    - `uninstall.sh` removes only what `install.sh` created and prints what it removed.
  - **Verify:** sandbox-HOME tests including the "dir with bin/ and lib/" regression.

- [ ] **P1-15 CI hardening** · `.github/workflows/ci.yml`
  - **Accept:**
    - Workflow `permissions: contents: read`; `contents: write` only on the `release` job.
    - Matrix: `ubuntu-latest` and `macos-latest`; on Ubuntu additionally run the suite with `AWK=mawk` and `AWK=gawk`.
    - ShellCheck covers `tests/` and `scripts/`.
    - Release job includes `CHANGELOG.md` and any new directories in the tarball and publishes `SHA256SUMS`.
  - **Verify:** green matrix on a PR; inspect a dry-run tarball listing.

### 1F. Release

- [ ] **P1-16 Docs and v0.2.0** · `README.md`, `CHANGELOG.md`, `docs/`
  - **Accept:**
    - `CHANGELOG.md` created (Keep a Changelog) with 0.1.0 and 0.2.0 entries.
    - README documents exit codes, supported awks, macOS notes, `--color`, `--ascii`, width behavior, and the troubleshooting section (v1 DB, missing sqlite3, locked DB).
    - `docs/ARCHITECTURE.md` edge-case table updated: every row marked fixed or deferred.
    - Release v0.2.0 via the `release-packager` skill checklist.
  - **Verify:** release checklist passes.

**Phase 1 exit criteria:** `make check` green on Ubuntu + macOS with mawk and gawk; no misalignment with CJK/emoji/long model ids at 80 and 120 columns; invalid input never reaches SQL; watch survives a locked DB; installer is pipe-safe.

---

## Phase 2 — Analytics & Cost Tracking (→ v0.3.0, v0.4.0, v0.5.0)

Theme: answer "what did I use, on which model, what did it cost, and how efficient was it?" from the same local DB. Every new capability must be scriptable through `--format`.

### 2A. Foundations (→ v0.3.0)

- [ ] **P2-01 Config file** · `lib/config.sh`, `bin/oc-daily`, `tests/`
  - **Accept:**
    - Reads `${OC_DAILY_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/oc-daily/config}`; lines are `KEY=VALUE`, `#` comments, no `source`/`eval`; unknown keys warn on stderr.
    - Precedence: CLI flag > environment > config file > built-in default. Keys: `daily_limit`, `db`, `color`, `ascii`, `default_view`, `refresh`.
    - `oc-daily config` prints effective settings with their source (`flag|env|file|default`); `oc-daily config path` prints the path.
    - Malformed line → error naming the file and line, exit 2.
  - **Verify:** tests for each precedence layer; ShellCheck clean.

- [ ] **P2-02 Date range filtering** · `bin/oc-daily`, `lib/queries.sh`
  - **Accept:**
    - `--since DATE`, `--until DATE`, `--days N`, `--month YYYY-MM`, `--today`, `--yesterday`; positional `N` keeps meaning "N rows".
    - Mutually exclusive combinations exit 2 with a clear message; dates validated like P1-03; ranges inclusive, evaluated in local time.
    - Works for daily, prompts (range lists days), and later views.
  - **Verify:** fixture spanning several days; boundary tests at midnight.

- [ ] **P2-03 Model and provider filters** · `bin/oc-daily`, `lib/queries.sh`
  - **Accept:**
    - `-m, --model PATTERN` (shell-style `*` globs, case-insensitive; repeatable). LIKE wildcards in user input are escaped.
    - `--exclude-model PATTERN`.
    - Provider filtering (`--provider`) enabled only after the provider field is verified and recorded in the schema contract (see P2-04); otherwise omitted from this task.
  - **Verify:** fixtures with three models including one with `_` and `%` in its name.

- [ ] **P2-04 Provider identity and schema survey** · `docs/ARCHITECTURE.md`, `lib/queries.sh`, fixtures
  - **Accept:**
    - Using `parser-schema-guard`, record every relevant field (provider/model ids, cost fields if any, finish reason, errors, titles in `session_v2`) with the OpenCode version observed.
    - A `provider/model` identity is available to queries with fallback to `model.id` when no provider exists.
    - New fixtures `v2-provider` and `v2-no-provider`; old fixtures unchanged and green.
  - **Verify:** `make test`; contract table diff reviewed.

### 2B. Output formats and exports (→ v0.3.0)

- [ ] **P2-05 Machine-readable output** · `lib/render.awk` (or `lib/emit.awk`), `bin/oc-daily`
  - **Accept:**
    - `--format table|tsv|csv|json` and `--json` alias; `--no-header` for tsv/csv.
    - CSV quoting per RFC 4180; JSON is a flat array of objects with a top-level `schema_version`, generated in awk with correct escaping (quotes, backslashes, control chars, UTF-8).
    - No ANSI or bars in non-table formats regardless of TTY; numbers are numbers, not formatted strings; units in field names (`total_tokens`, `uncached_tokens`, not `_M`/`_K`).
    - Output validated in CI with `python3 -m json.tool` (CI only, not runtime) and a CSV round-trip check.
  - **Verify:** golden files; hostile fixture (quotes, commas, newlines, emoji in prompts and model ids).

- [ ] **P2-06 Export to file** · `bin/oc-daily`
  - **Accept:** `-o, --output FILE` writes the chosen format atomically (temp file + `mv`), refuses to overwrite without `--force`, and works with every view.
  - **Verify:** tests for overwrite refusal and atomicity.

### 2C. Tokens, cache and efficiency (→ v0.4.0)

- [ ] **P2-07 Token breakdown view** · `--tokens`
  - **Accept:**
    - Columns: input, output, reasoning, cache read, cache write, `cache%` = cache_read / (input + cache_read + cache_write), `avg_tok/req`.
    - Available per day×model and per prompt; the cached vs uncached split matches existing `total_M`/`uncached_K` figures exactly (test asserts the identity).
  - **Verify:** hand-computed expectations in fixture comments.

- [ ] **P2-08 Efficiency statistics** · `--stats`
  - **Accept:**
    - Per model and range: requests, median and p95 tokens per request, median and p95 requests per prompt, busiest hour.
    - Percentiles computed in awk or SQL on ≥ 1 row without dividing by zero; defined output for a single request.
  - **Verify:** fixtures with known distributions.

- [ ] **P2-09 Top prompts** · `--top N [--by requests|tokens]`
  - **Accept:** Lists the N most expensive prompts in the range with date, time, label, requests, tokens, cost (when available); ties broken deterministically.

### 2D. Cost estimation (→ v0.4.0)

- [ ] **P2-10 Price table** · `share/prices.tsv`, `lib/pricing.sh`, `install.sh`
  - **Accept:**
    - TSV columns: `provider`, `model_glob`, `input_per_M`, `output_per_M`, `cache_read_per_M`, `cache_write_per_M`, `currency`, `source_url`, `as_of`.
    - Ships only rows verified against official pricing pages at release time, each with `source_url` and `as_of`; free-tier models listed with explicit `0`. No guessed values.
    - User overrides in `~/.config/oc-daily/prices.tsv` take precedence by first matching row; later rows may refine earlier ones (documented).
    - `install.sh` copies `share/`; tarball includes it.
  - **Verify:** parser tests with malformed rows (error names file and line).

- [ ] **P2-11 `--cost` column** · `lib/queries.sh`, `lib/render.awk`
  - **Accept:**
    - Cost = Σ(tokens × rate / 1,000,000) per category; models without a price row show `?` and are excluded from totals with a footer note `N models unpriced`.
    - Currency symbol from the table; mixed currencies are not summed.
    - Daily, prompts, `--tokens`, `--top`, and JSON/CSV all carry `cost` consistently.
    - Reasoning tokens use the output rate unless the row specifies otherwise (documented, overridable column `reasoning_per_M`).
  - **Verify:** golden cost fixtures with hand-calculated totals; rounding rule documented (4 decimals internal, 2 displayed).

- [ ] **P2-12 Budgets** · config keys `budget_daily`, `budget_monthly`
  - **Accept:** When set, summary shows spend vs budget with the same 20-cell bar; exceeding turns the bar red (when color is on) and is reflected in JSON (`over_budget: true`).

### 2E. Drill-down and comparison (→ v0.5.0)

- [ ] **P2-13 Per-model limits** · config keys `limit.<model-glob>.rpd`, `.tpm`, `.tpd`
  - **Accept:** The daily `est%` bar scales per model from its configured limit, falling back to `OPENCODE_DAILY_LIMIT`; the header states which limit applied. No built-in provider limits are shipped unless sourced and dated like prices.

- [ ] **P2-14 Session drill-down** · `--sessions [DAY]`, `-s ID|latest`
  - **Accept:**
    - `--sessions` lists sessions for the day (id prefix, start time, prompts, requests, tokens, cost, models used, title if verified in P2-04).
    - `-s ID` (unique prefix; ambiguous prefix exits 2 listing candidates) shows that session's prompt-by-prompt table; `latest` picks the most recent by activity.
  - **Verify:** multi-session fixture.

- [ ] **P2-15 Model comparison** · `--compare MODEL_A MODEL_B [range]`
  - **Accept:** Side-by-side table for the range: requests, tokens, cache%, tokens/request, cost, requests/prompt, with a delta column (`B vs A`). Missing model → clear error exit 2. Pattern arguments must resolve to exactly one model each, else list matches.

- [ ] **P2-16 Roll-ups** · `--by day|week|month|model|session`
  - **Accept:** Aggregates the chosen dimension; weeks start Monday (documented); output keys stable in JSON; works with `--cost`, `--tokens`, filters.

- [ ] **P2-17 Releases** · v0.3.0 (P2-01…P2-06), v0.4.0 (P2-07…P2-12), v0.5.0 (P2-13…P2-16) via `release-packager`.

**Phase 2 exit criteria:** every view is filterable and exportable; cost never shows an unsourced number; JSON schema documented in README and covered by golden tests; docs/ARCHITECTURE.md schema contract is complete.

---

## Phase 3 — TUI & Ecosystem (→ v0.6.0 … v1.0.0)

Theme: a pleasant live monitor, early warnings about free-tier limits, and easy installation and upgrade everywhere.

### 3A. Live monitor (→ v0.6.0)

- [ ] **P3-01 Dashboard header** · `-w`
  - **Accept:** Watch mode shows a header with today's requests, tokens, cost, requests per hour (last 60 min), projected end-of-day requests, and time since last request; header degrades gracefully below 80 columns.

- [ ] **P3-02 Interactive keys** · `-w`
  - **Accept:**
    - Keys: `d` daily, `p` prompts, `t` tokens, `s` sessions, `[` `]` previous/next day, `m` cycle model filter, `+` `-` change refresh, `r` refresh now, `?` help overlay, `q` quit; arrow keys do not print escape garbage.
    - Key handling uses `read -rsn1` plus escape-sequence draining; works on Bash 3.2.
    - Status line shows the active view, filter, and refresh.
  - **Verify:** scripted pseudo-TTY test where available; otherwise manual checklist in the PR.

- [ ] **P3-03 Hourly activity strip** · `--hours`, watch header
  - **Accept:** 24-cell sparkline using `▁▂▃▄▅▆▇█` (ASCII fallback `.:-=+*#%`) of requests per hour for the selected day, with the busiest hour labeled.

### 3B. Alerts (→ v0.7.0)

- [ ] **P3-04 Threshold alerts** · config `alert.rpd`, `alert.tpm`, `alert.cost`; flags `--alert rpd=80%`
  - **Accept:**
    - RPD alert uses the effective daily limit; TPM uses a rolling 60-second window computed from `time_created` of assistant rows.
    - Watch mode: bars turn yellow at warn (default 70%), red at crit (default 90%); status line shows `ALERT`; optional terminal bell once per crossing (`--bell`).
    - One-shot mode: `--check` prints a single status line and exits 0 (ok), 3 (warn), or 4 (crit) for use in prompts and scripts.
    - `--notify-cmd CMD` runs CMD with `OC_DAILY_ALERT=<name>` in the environment once per crossing (no shell interpolation of DB data).
  - **Verify:** fixture with timestamps relative to a faked "now" (`OC_DAILY_NOW_MS` test hook).

- [ ] **P3-05 Burn-rate and ETA** · watch header, `--check`
  - **Accept:** Shows estimated time until the daily limit at the recent pace; shows `—` when pace is zero; never divides by zero.

### 3C. Shell integration (→ v0.8.0)

- [ ] **P3-06 Shell completions** · `completions/oc-daily.bash`, `_oc-daily` (zsh), `oc-daily.fish`
  - **Accept:** Complete flags, formats, view names, `--model` values from the DB (read-only, cached per invocation), and dates; `oc-daily completion bash|zsh|fish` prints the script; installer offers to install them without editing rc files silently.

- [ ] **P3-07 Man page** · `man/oc-daily.1`
  - **Accept:** Documents all flags, env vars, config keys, exit codes, and file locations; `install.sh` installs it to `~/.local/share/man/man1`; CI checks that every flag in `--help` appears in the man page.

- [ ] **P3-08 Prompt segment** · `oc-daily --check --format short`
  - **Accept:** Single-line output like `oc 142/300 47%` suitable for tmux or PS1, executes in < 100 ms on a typical DB (measure and record).

### 3D. Distribution (→ v0.9.0)

- [ ] **P3-09 Self-update** · `oc-daily update [--check] [--version vX.Y.Z]`
  - **Accept:**
    - Downloads the release tarball and `SHA256SUMS`, verifies the checksum, replaces `~/.local/share/oc-daily` atomically, keeps a rollback copy until the next successful run.
    - `--check` prints current vs latest and exits 0 (up to date) or 10 (update available) without changing anything.
    - Refuses with guidance when installed via Homebrew or when the install dir is not writable; works offline-fail-safe (clear error, nothing modified).
  - **Verify:** tests against a local `file://` mock release directory.

- [ ] **P3-10 Checksums and provenance** · CI release job
  - **Accept:** Releases publish `SHA256SUMS`; `install.sh` verifies the tarball when installing a tag; README documents manual verification.

- [ ] **P3-11 Homebrew tap** · new repo `homebrew-tap`, formula `oc-daily`
  - **Accept:** `brew install FarhanTausif/tap/oc-daily` installs a release tarball with a pinned `sha256`, `depends_on "sqlite"` is not required on macOS but is declared for Linux, test block runs `oc-daily --version`; a CI job (or documented script) opens a formula bump PR on each release.

- [ ] **P3-12 Other channels (optional)** · evaluate AUR and Nix packaging after the tap is stable; record the decision in `docs/ARCHITECTURE.md`.

### 3E. 1.0 stabilization (→ v1.0.0)

- [ ] **P3-13 Interface freeze** · docs
  - **Accept:** Flags, env vars, config keys, exit codes, and the JSON/CSV schemas are listed in `docs/INTERFACE.md` with a stability policy (SemVer for these; table layout excluded); deprecated aliases are warned about for one minor before removal.

- [ ] **P3-14 Performance and scale check**
  - **Accept:** Benchmarks on a generated DB with ≥ 1,000,000 `session_message` rows: daily view < 1 s, prompts view for one day < 1 s, watch tick < 250 ms; add or document an index recommendation only if measurements demand it (never modify the OpenCode DB; use query shape changes instead).

- [ ] **P3-15 Release v1.0.0** after a two-week soak on the maintainer's real usage and no open Phase 1–3 bugs.

**Phase 3 exit criteria:** installable via script and Homebrew, upgradable with `oc-daily update`, completions and man page shipped, alerts usable in watch mode and in scripts, interface documented and frozen.

---

## Backlog (unscheduled, not committed)

- Optional OpenCode integration: a project command or plugin that runs `oc-daily --check --format short` and shows it in the OpenCode session.
- Weekly summary email/Markdown report (`--report week`) built on `--format json`.
- Heatmap of hours × weekdays; per-agent/mode breakdown if the schema exposes it.
- Windows/WSL notes in README (native Windows out of scope).
- Re-evaluate AD-1 if JSON features or the TUI outgrow awk; the likely alternatives are a single static binary in Go or Rust, kept as a separate `oc-daily-ng` experiment, not a rewrite of this repo.

## Risks

| Risk | Mitigation |
| --- | --- |
| OpenCode changes its JSON shape between v2 minors | `parser-schema-guard` workflow, COALESCE fallbacks, preserved old fixtures, schema table with observed versions |
| Awk differences (mawk/gawk/BSD) | AD-9, awk matrix in CI from P1-15 |
| Cost numbers go stale | AD-5: sourced + dated rows, `?` for unknown, price audit step in every release checklist |
| Live DB contention | AD-3: read-only + busy timeout; P1-12 tolerance |
| Scope creep into a heavy tool | Zero-dependency rule; each Phase has exit criteria; new ideas go to Backlog first |
