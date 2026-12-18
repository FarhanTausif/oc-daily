#!/usr/bin/env bash
# tests/fixtures/make-db.sh — Build synthetic OpenCode v2 SQLite databases for testing
# Usage: make-db.sh <fixture-name> <output.db>
# Fixtures: v2-basic, v1-legacy, empty, null-model, attachment-only-prompt, no-cache-fields,
#           two-sessions-same-second, cross-midnight, wide-chars, long-models, v2-provider, v2-no-provider

set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: $0 <fixture-name> <output.db>" >&2
  exit 1
fi

FIXTURE="$1"
OUT_DB="$2"

# Create a temporary SQL file
TMP_SQL="$(mktemp -t oc-daily-sql.XXXXXX).sql"
trap 'rm -f "$TMP_SQL"' EXIT

NOW_MS=$(( $(date +%s) * 1000 ))

# Helper to add a user message
add_user() {
  local id="$1" session="$2" seq="$3" text="$4" time_ms="$5"
  cat >> "$TMP_SQL" <<EOI
INSERT INTO session_message VALUES ('$id', '$session', 'user', $seq, $time_ms, $time_ms, '{"text":$(printf '%s' "$text" | jq -Rs .)}');
EOI
}

# Helper to add an assistant message
add_assistant() {
  local id="$1" session="$2" seq="$3" model="$4" input_tok="$5" output_tok="$6" reasoning_tok="$7" cache_read="$8" cache_write="$9" time_ms="${10}"
  cat >> "$TMP_SQL" <<EOI
INSERT INTO session_message VALUES ('$id', '$session', 'assistant', $seq, $time_ms, $time_ms, '{"model":{"id":$(printf '%s' "$model" | jq -Rs .)},"tokens":{"input":$input_tok,"output":$output_tok,"reasoning":$reasoning_tok,"cache":{"read":$cache_read,"write":$cache_write}}}');
EOI
}

# Helper for assistant with minimal fields (for no-cache-fields)
add_assistant_minimal() {
  local id="$1" session="$2" seq="$3" model="$4" input_tok="$5" output_tok="$6" time_ms="$7"
  cat >> "$TMP_SQL" <<EOI
INSERT INTO session_message VALUES ('$id', '$session', 'assistant', $seq, $time_ms, $time_ms, '{"model":{"id":$(printf '%s' "$model" | jq -Rs .)},"tokens":{"input":$input_tok,"output":$output_tok}}');
EOI
}

# Helper for assistant with null model
add_assistant_null_model() {
  local id="$1" session="$2" seq="$3" input_tok="$4" output_tok="$5" time_ms="$6"
  cat >> "$TMP_SQL" <<EOI
INSERT INTO session_message VALUES ('$id', '$session', 'assistant', $seq, $time_ms, $time_ms, '{"model":{"id":null},"tokens":{"input":$input_tok,"output":$output_tok,"reasoning":0,"cache":{"read":0,"write":0}}}');
EOI
}

# Helper for assistant with provider (v2-provider)
add_assistant_provider() {
  local id="$1" session="$2" seq="$3" provider="$4" model="$5" input_tok="$6" output_tok="$7" time_ms="$8"
  cat >> "$TMP_SQL" <<EOI
INSERT INTO session_message VALUES ('$id', '$session', 'assistant', $seq, $time_ms, $time_ms, '{"model":{"provider":$(printf '%s' "$provider" | jq -Rs .),"id":$(printf '%s' "$model" | jq -Rs .)},"tokens":{"input":$input_tok,"output":$output_tok,"reasoning":0,"cache":{"read":0,"write":0}}}');
EOI
}

# Legacy message table insert
add_legacy() {
  local id="$1" session="$2" role="$3" content="$4" time_ms="$5"
  cat >> "$TMP_SQL" <<EOI
INSERT INTO message VALUES ('$id', '$session', '$role', $(printf '%s' "$content" | jq -Rs .), $time_ms);
EOI
}

# Build schema and data in a single case
case "$FIXTURE" in
  v2-basic)
    cat > "$TMP_SQL" <<'EOF'
CREATE TABLE session_message (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL,
  type TEXT NOT NULL,
  seq INTEGER NOT NULL,
  time_created INTEGER NOT NULL,
  time_updated INTEGER NOT NULL,
  data TEXT NOT NULL
);
EOF
    add_user 'm1' 's1' 1 'build REST API' "$NOW_MS"
    add_assistant 'm2' 's1' 2 'deepseek-v4.1-flash-free' 1200 300 0 8000 0 "$NOW_MS"
    add_assistant 'm3' 's1' 3 'deepseek-v4.1-flash-free' 500 200 0 9500 0 "$NOW_MS"
    ;;

  v1-legacy)
    cat > "$TMP_SQL" <<'EOF'
CREATE TABLE message (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL,
  role TEXT NOT NULL,
  content TEXT NOT NULL,
  created_at INTEGER NOT NULL
);
EOF
    add_legacy 'm1' 's1' 'user' 'hello world' "$NOW_MS"
    add_legacy 'm2' 's1' 'assistant' 'response' "$NOW_MS"
    ;;

  empty)
    cat > "$TMP_SQL" <<'EOF'
CREATE TABLE session_message (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL,
  type TEXT NOT NULL,
  seq INTEGER NOT NULL,
  time_created INTEGER NOT NULL,
  time_updated INTEGER NOT NULL,
  data TEXT NOT NULL
);
EOF
    ;;

  null-model)
    cat > "$TMP_SQL" <<'EOF'
CREATE TABLE session_message (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL,
  type TEXT NOT NULL,
  seq INTEGER NOT NULL,
  time_created INTEGER NOT NULL,
  time_updated INTEGER NOT NULL,
  data TEXT NOT NULL
);
EOF
    add_user 'm1' 's1' 1 'test prompt' "$NOW_MS"
    add_assistant_null_model 'm2' 's1' 2 100 50 "$NOW_MS"
    ;;

  attachment-only-prompt)
    cat > "$TMP_SQL" <<'EOF'
CREATE TABLE session_message (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL,
  type TEXT NOT NULL,
  seq INTEGER NOT NULL,
  time_created INTEGER NOT NULL,
  time_updated INTEGER NOT NULL,
  data TEXT NOT NULL
);
EOF
    add_user 'm1' 's1' 1 '' "$NOW_MS"
    add_assistant 'm2' 's1' 2 'test-model' 200 100 0 0 0 "$NOW_MS"
    ;;

  no-cache-fields)
    cat > "$TMP_SQL" <<'EOF'
CREATE TABLE session_message (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL,
  type TEXT NOT NULL,
  seq INTEGER NOT NULL,
  time_created INTEGER NOT NULL,
  time_updated INTEGER NOT NULL,
  data TEXT NOT NULL
);
EOF
    add_user 'm1' 's1' 1 'minimal tokens' "$NOW_MS"
    add_assistant_minimal 'm2' 's1' 2 'minimal-model' 150 75 "$NOW_MS"
    ;;

  two-sessions-same-second)
    cat > "$TMP_SQL" <<'EOF'
CREATE TABLE session_message (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL,
  type TEXT NOT NULL,
  seq INTEGER NOT NULL,
  time_created INTEGER NOT NULL,
  time_updated INTEGER NOT NULL,
  data TEXT NOT NULL
);
EOF
    add_user 'm1' 'sess-a' 1 'first prompt' "$NOW_MS"
    add_assistant 'm2' 'sess-a' 2 'model-a' 100 50 0 0 0 "$NOW_MS"
    add_user 'm3' 'sess-b' 1 'second prompt' "$NOW_MS"
    add_assistant 'm4' 'sess-b' 2 'model-b' 200 100 0 0 0 "$NOW_MS"
    ;;

  cross-midnight)
    cat > "$TMP_SQL" <<'EOF'
CREATE TABLE session_message (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL,
  type TEXT NOT NULL,
  seq INTEGER NOT NULL,
  time_created INTEGER NOT NULL,
  time_updated INTEGER NOT NULL,
  data TEXT NOT NULL
);
EOF
    BEFORE_MIDNIGHT=1766123990000
    AFTER_MIDNIGHT=1766124010000
    add_user 'm1' 's1' 1 'late night prompt' "$BEFORE_MIDNIGHT"
    add_assistant 'm2' 's1' 2 'night-model' 100 50 0 0 0 "$AFTER_MIDNIGHT"
    ;;

  wide-chars)
    cat > "$TMP_SQL" <<'EOF'
CREATE TABLE session_message (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL,
  type TEXT NOT NULL,
  seq INTEGER NOT NULL,
  time_created INTEGER NOT NULL,
  time_updated INTEGER NOT NULL,
  data TEXT NOT NULL
);
EOF
    add_user 'm1' 's1' 1 '测试中文 🚀 café naïve' "$NOW_MS"
    add_assistant 'm2' 's1' 2 'wide-model' 100 50 0 0 0 "$NOW_MS"
    ;;

  long-models)
    cat > "$TMP_SQL" <<'EOF'
CREATE TABLE session_message (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL,
  type TEXT NOT NULL,
  seq INTEGER NOT NULL,
  time_created INTEGER NOT NULL,
  time_updated INTEGER NOT NULL,
  data TEXT NOT NULL
);
EOF
    add_user 'm1' 's1' 1 'long model test' "$NOW_MS"
    add_assistant 'm2' 's1' 2 'openrouter/anthropic/claude-3.5-sonnet-20241022:free' 100 50 0 0 0 "$NOW_MS"
    add_assistant 'm3' 's1' 3 'glm/glm-5.2-preview-20241201:free' 200 100 0 0 0 "$NOW_MS"
    add_assistant 'm4' 's1' 4 'nemotron/nvidia/nemotron-3-ultra-550b-a55b:free' 300 150 0 0 0 "$NOW_MS"
    ;;

  v2-provider)
    cat > "$TMP_SQL" <<'EOF'
CREATE TABLE session_message (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL,
  type TEXT NOT NULL,
  seq INTEGER NOT NULL,
  time_created INTEGER NOT NULL,
  time_updated INTEGER NOT NULL,
  data TEXT NOT NULL
);
EOF
    add_user 'm1' 's1' 1 'provider test' "$NOW_MS"
    add_assistant_provider 'm2' 's1' 2 'openrouter' 'anthropic/claude-3.5-sonnet' 100 50 "$NOW_MS"
    add_assistant_provider 'm3' 's1' 3 'openai' 'gpt-4o' 200 100 "$NOW_MS"
    ;;

  v2-no-provider)
    cat > "$TMP_SQL" <<'EOF'
CREATE TABLE session_message (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL,
  type TEXT NOT NULL,
  seq INTEGER NOT NULL,
  time_created INTEGER NOT NULL,
  time_updated INTEGER NOT NULL,
  data TEXT NOT NULL
);
EOF
    add_user 'm1' 's1' 1 'no provider test' "$NOW_MS"
    add_assistant 'm2' 's1' 2 'plain-model' 100 50 0 0 0 "$NOW_MS"
    ;;

  *)
    echo "Unknown fixture: $FIXTURE" >&2
    echo "Available: v2-basic, v1-legacy, empty, null-model, attachment-only-prompt, no-cache-fields, two-sessions-same-second, cross-midnight, wide-chars, long-models, v2-provider, v2-no-provider" >&2
    exit 1
    ;;
esac

sqlite3 "$OUT_DB" < "$TMP_SQL"