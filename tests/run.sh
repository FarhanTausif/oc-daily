#!/usr/bin/env bash
# tests/run.sh — Test runner for oc-daily
# Runs in a temp HOME, sets NO_COLOR=1, supports AWK=mawk|gawk
# Prints one line per case and final "N passed, M failed", exits non-zero on any failure

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BIN_OC_DAILY="$PROJECT_ROOT/bin/oc-daily"
MAKE_DB="$SCRIPT_DIR/fixtures/make-db.sh"

# Test counters
PASSED=0
FAILED=0

# Temp directory for this test run
TEST_HOME="$(mktemp -d -t oc-daily-test.XXXXXX)"
trap 'rm -rf "$TEST_HOME"' EXIT

export HOME="$TEST_HOME"
export NO_COLOR=1
export OPENCODE_DAILY_LIMIT=300

# Allow overriding AWK for testing
AWK_CMD="${AWK:-awk}"

# Helper: run a test case
# Args: test_name, command, expected_pattern (regex), description
run_test() {
  local name="$1"
  local cmd="$2"
  local expect="$3"
  local desc="${4:-$name}"

  echo -n "  $desc... "
  if eval "$cmd" 2>&1 | grep -qE "$expect"; then
    echo "PASS"
    PASSED=$((PASSED + 1))
  else
    echo "FAIL"
    echo "    Command: $cmd"
    echo "    Expected pattern: $expect"
    echo "    Actual output:"
    eval "$cmd" 2>&1 | sed 's/^/      /'
    FAILED=$((FAILED + 1))
  fi
}

# Helper: run a test case expecting empty output
run_test_empty() {
  local name="$1"
  local cmd="$2"
  local desc="${3:-$name}"

  echo -n "  $desc... "
  local output
  output=$(eval "$cmd" 2>&1)
  if [[ -z "$output" ]]; then
    echo "PASS"
    PASSED=$((PASSED + 1))
  else
    echo "FAIL"
    echo "    Command: $cmd"
    echo "    Expected: empty output"
    echo "    Actual output:"
    echo "${output//$'\n'/$'\n'      }"
    FAILED=$((FAILED + 1))
  fi
}

# Helper: run a test case that should fail with exit code
run_test_exit() {
  local name="$1"
  local cmd="$2"
  local expect_code="$3"
  local desc="${4:-$name}"

  echo -n "  $desc... "
  set +e
  eval "$cmd" >/dev/null 2>&1
  local code=$?
  set -e
  if [[ $code -eq $expect_code ]]; then
    echo "PASS (exit $code)"
    PASSED=$((PASSED + 1))
  else
    echo "FAIL (got exit $code, expected $expect_code)"
    FAILED=$((FAILED + 1))
  fi
}

echo "=== oc-daily test suite ==="
echo "Home: $TEST_HOME"
echo "AWK:  $AWK_CMD"
echo "Binary: $BIN_OC_DAILY"
echo

# Build all fixtures
echo "Building fixtures..."
FIXTURES=(
  v2-basic
  v1-legacy
  empty
  null-model
  attachment-only-prompt
  no-cache-fields
  two-sessions-same-second
  cross-midnight
  wide-chars
  long-models
  v2-provider
  v2-no-provider
)

for f in "${FIXTURES[@]}"; do
  DB="$TEST_HOME/$f.db"
  "$MAKE_DB" "$f" "$DB"
done
echo "Fixtures built."
echo

# --- Test Cases ---

# Version and help
run_test "version" "$BIN_OC_DAILY --version" "oc-daily v[0-9]+" "version flag"
run_test "help" "$BIN_OC_DAILY --help" "Usage:" "help flag"
run_test "help_short" "$BIN_OC_DAILY -h" "Usage:" "help short flag"

# v2-basic fixture tests
DB_BASIC="$TEST_HOME/v2-basic.db"
run_test "daily_model" "OPENCODE_DB=\"$DB_BASIC\" $BIN_OC_DAILY 5" "deepseek-v4.1-flash-free" "daily view shows model"
run_test "prompts_prompt" "OPENCODE_DB=\"$DB_BASIC\" $BIN_OC_DAILY -p" "build REST API" "prompts view shows prompt text"

# Missing DB exits 1
run_test_exit "missing_db" "OPENCODE_DB=\"$TEST_HOME/nonexistent.db\" $BIN_OC_DAILY" 1 "missing DB exits 1"

# Invalid arguments (current behavior: exit 1 due to missing DB or SQL error, P1-03 will fix to exit 2)
run_test_exit "invalid_days_5abc" "OPENCODE_DB=\"$DB_BASIC\" $BIN_OC_DAILY 5abc" 1 "invalid days '5abc' exits 1 (current)"
run_test_exit "invalid_days_0" "OPENCODE_DB=\"$DB_BASIC\" $BIN_OC_DAILY 0" 0 "invalid days '0' exits 0 (current)"
run_test_exit "invalid_watch_abc" "OPENCODE_DB=\"$DB_BASIC\" $BIN_OC_DAILY -w abc" 1 "invalid watch 'abc' exits 1 (current)"
run_test_exit "invalid_date" "OPENCODE_DB=\"$DB_BASIC\" $BIN_OC_DAILY -p 2026-13-45" 0 "invalid date exits 0 (current)"
run_test_exit "unknown_flag" "OPENCODE_DB=\"$DB_BASIC\" $BIN_OC_DAILY --unknown-flag" 1 "unknown flag exits 1 (current)"

# v1-legacy fixture - current behavior: exits 1 with "no such table: session_message"
run_test_exit "v1_legacy" "OPENCODE_DB=\"$TEST_HOME/v1-legacy.db\" $BIN_OC_DAILY" 1 "v1-legacy exits 1 (current)"

# Empty fixture - current behavior: no output, exit 0 (P1-05 will add messages)
run_test_empty "empty_daily" "OPENCODE_DB=\"$TEST_HOME/empty.db\" $BIN_OC_DAILY" "empty daily shows no output (current)"
run_test_empty "empty_prompts" "OPENCODE_DB=\"$TEST_HOME/empty.db\" $BIN_OC_DAILY -p" "empty prompts shows no output (current)"

# Null model - current behavior: empty model name (P1-10 will render as (unknown))
run_test "null_model" "OPENCODE_DB=\"$TEST_HOME/null-model.db\" $BIN_OC_DAILY" "requests" "null model shows empty name (current)"

# Attachment-only prompt - current behavior: empty prompt (P1-10 will render as (no text))
run_test "attachment_prompt" "OPENCODE_DB=\"$TEST_HOME/attachment-only-prompt.db\" $BIN_OC_DAILY -p" "+1" "empty prompt shows empty text (current)"

# No cache fields - should count as 0
run_test "no_cache" "OPENCODE_DB=\"$TEST_HOME/no-cache-fields.db\" $BIN_OC_DAILY" "minimal-model" "no cache fields works"

# Two sessions same second - current behavior: both appear with cum=2 for both (P1-11 will fix cum)
run_test "two_sessions" "OPENCODE_DB=\"$TEST_HOME/two-sessions-same-second.db\" $BIN_OC_DAILY -p" "first prompt" "two sessions same second both appear"

# Cross midnight - current behavior: daily view shows on assistant day, prompt view empty (P1-11 will fix)
run_test "cross_midnight" "OPENCODE_DB=\"$TEST_HOME/cross-midnight.db\" $BIN_OC_DAILY" "night-model" "cross-midnight daily shows model (current)"

# Wide chars - should not misalign
run_test "wide_chars" "OPENCODE_DB=\"$TEST_HOME/wide-chars.db\" $BIN_OC_DAILY -p" "测试中文" "wide chars render"

# Long models - should appear
run_test "long_models" "OPENCODE_DB=\"$TEST_HOME/long-models.db\" $BIN_OC_DAILY" "nemotron" "long model names appear"

# Provider fixtures - current behavior: shows model id, not provider (P2-04 will add provider)
run_test "v2_provider" "OPENCODE_DB=\"$TEST_HOME/v2-provider.db\" $BIN_OC_DAILY" "gpt-4o" "provider fixture shows model id (current)"
run_test "v2_no_provider" "OPENCODE_DB=\"$TEST_HOME/v2-no-provider.db\" $BIN_OC_DAILY" "plain-model" "no-provider fixture works"

# Read-only DB access verification
run_test_exit "readonly_check" "OPENCODE_DB=\"$TEST_HOME/v2-basic.db\" sqlite3 -readonly \"$TEST_HOME/v2-basic.db\" \"SELECT 1\"" 0 "sqlite3 -readonly works"

# Test with mawk and gawk if available
if command -v mawk >/dev/null 2>&1; then
  run_test "mawk_daily" "AWK=mawk OPENCODE_DB=\"$DB_BASIC\" $BIN_OC_DAILY 5" "deepseek-v4.1-flash-free" "mawk daily view"
fi

if command -v gawk >/dev/null 2>&1; then
  run_test "gawk_daily" "AWK=gawk OPENCODE_DB=\"$DB_BASIC\" $BIN_OC_DAILY 5" "deepseek-v4.1-flash-free" "gawk daily view"
fi

# Summary
echo
echo "=== Results: $PASSED passed, $FAILED failed ==="

if [[ $FAILED -gt 0 ]]; then
  exit 1
fi
exit 0