#!/usr/bin/env bash

sql_ro() {
  sqlite3 -readonly -cmd '.timeout 2000' "$@"
}

query_prompts() {
  local db_path="$1"
  local target_day="$2"

  sql_ro -tabs -header "$db_path" "
  WITH tagged AS (
    SELECT
      session_id,
      seq,
      type,
      time_created,
      data,
      SUM(CASE WHEN type = 'user' THEN 1 ELSE 0 END) OVER (
        PARTITION BY session_id ORDER BY seq
      ) AS prompt_group
    FROM session_message
  ),
  prompts AS (
    SELECT
      session_id,
      prompt_group,
      MIN(time_created) AS first_ms,
      time(MIN(time_created) / 1000, 'unixepoch', 'localtime') AS time,
      REPLACE(REPLACE(SUBSTR(
        MAX(CASE WHEN type = 'user' THEN COALESCE(json_extract(data, '$.text'), '') END),
        1, 32
      ), char(10), ' '), char(13), ' ') AS prompt,
      COUNT(CASE WHEN type = 'assistant' THEN 1 END) AS steps,
      ROUND(SUM(CASE WHEN type = 'assistant' THEN
        COALESCE(json_extract(data, '$.tokens.input'), 0) +
        COALESCE(json_extract(data, '$.tokens.output'), 0) +
        COALESCE(json_extract(data, '$.tokens.reasoning'), 0) +
        COALESCE(json_extract(data, '$.tokens.cache.read'), 0) +
        COALESCE(json_extract(data, '$.tokens.cache.write'), 0)
      ELSE 0 END) / 1000000.0, 2) AS total_M
    FROM tagged
    WHERE date(time_created / 1000, 'unixepoch', 'localtime') = '$target_day'
      AND prompt_group > 0
    GROUP BY session_id, prompt_group
    HAVING steps > 0
  )
  SELECT
    ROW_NUMBER() OVER (ORDER BY first_ms ASC, session_id ASC) AS num,
    time,
    prompt,
    steps,
    ROW_NUMBER() OVER (ORDER BY first_ms ASC, session_id ASC) AS cum_steps,
    printf('%.2f', total_M) AS total_M
  FROM prompts
  ORDER BY first_ms ASC, session_id ASC;
  "
}

query_daily() {
  local db_path="$1"
  local limit="$2"

  sql_ro -tabs -header "$db_path" "
  SELECT
    date(time_created / 1000, 'unixepoch', 'localtime') AS day,
    json_extract(data, '$.model.id') AS model,
    COUNT(*) AS steps,
    printf('%.2f', ROUND(SUM(
      COALESCE(json_extract(data, '$.tokens.input'), 0) +
      COALESCE(json_extract(data, '$.tokens.output'), 0) +
      COALESCE(json_extract(data, '$.tokens.reasoning'), 0) +
      COALESCE(json_extract(data, '$.tokens.cache.read'), 0) +
      COALESCE(json_extract(data, '$.tokens.cache.write'), 0)
    ) / 1000000.0, 2)) AS total_M,
    printf('%.1f', ROUND(SUM(
      COALESCE(json_extract(data, '$.tokens.input'), 0) +
      COALESCE(json_extract(data, '$.tokens.output'), 0) +
      COALESCE(json_extract(data, '$.tokens.reasoning'), 0)
    ) / 1000.0, 1)) AS uncached_K
  FROM session_message
  WHERE type = 'assistant'
  GROUP BY day, model
  ORDER BY day DESC, steps DESC
  LIMIT $limit;
  "
}
