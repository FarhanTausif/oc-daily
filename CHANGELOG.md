# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- ANSI-safe, awk-independent padding in render.awk (P1-06)
- Display-width text helper functions (dwidth, trunc, pad) for UTF-8/CJK/emoji support (P1-07)
- Terminal width awareness with responsive layouts (full/compact/text) (P1-08)
- Long model identifier smart truncation preserving vendor prefix and variant suffix (P1-09)
- `--wide` flag to show full model identifiers (P1-09)
- `--color auto|always|never` flag for ANSI color control (P1-09b)
- `--ascii` flag for ASCII-only bars and glyphs (P1-09b)
- Automatic ASCII mode detection for non-UTF-8 locales (P1-09b)
- NULL/empty model renders as `(unknown)`, empty prompt as `(no text)` (P1-10)
- Prompt ordering by MIN(time_created) ms then session_id (P1-11)
- Cumulative count uses ROW_NUMBER-style (no shared cum. values) (P1-11)
- Cross-midnight prompts appear on day of first assistant step (P1-11)
- Watch mode hardening: transient DB failure handling, SIGWINCH redraw, interactive TTY requirement, minimum 1s interval (P1-12)
- Single-source version verification script (scripts/check-version.sh) (P1-13)
- `OC_DAILY_REF` environment variable for install.sh (branch or tag) (P1-14)
- Install.sh verifies binary after installation (P1-14)
- Install.sh copies all runtime directories (bin, lib, share) (P1-14)
- Uninstall.sh lists removed files (P1-14)
- CI: Version verification on tag, SHA256SUMS generation (P1-15)

### Changed
- ShellCheck fixes: `grep <<<` instead of `echo | grep`, `cp -R` for POSIX, avoid eval in pipefail (pre-P1-06)
- Portable `mktemp` without `--suffix` for macOS/BSD compatibility
- Test pattern escaping for macOS/BSD grep
- Render.awk uses display width instead of byte/character width for all columns
- Bars printed with `%s` followed by literal spaces (no `%-Ns` on ANSI strings)
- Color output stripped equals NO_COLOR=1 output byte-for-byte
- Header underlines match data column widths exactly

### Fixed
- macOS/BSD `mktemp` compatibility (no `--suffix`)
- macOS/BSD `grep` regex `+` operator requires escaping
- Watch mode hangs on non-interactive terminals
- Model truncation now preserves distinguishing suffixes
- Cumulative prompt count no longer merges same-second prompts

## [0.1.0] - 2026-12-17

### Added
- Daily summary per day × model: requests, daily estimate bar, est%, total_M, uncached_K
- Prompt-by-prompt view with +requests, spike bar, cumulative bar and tokens
- Built-in live monitor (-w [SECONDS], -p combinable, q/Ctrl+C to exit)
- Environment variables: OPENCODE_DB, OPENCODE_DAILY_LIMIT, NO_COLOR
- install.sh / uninstall.sh with symlink-aware ROOT_DIR resolution
- CI: ShellCheck, install + e2e on synthetic DB, release tarball on v* tags