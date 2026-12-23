#!/bin/bash
# Run: bash context-usage.test.sh
hook="$(dirname "$0")/context-usage.sh"
TMPDIR=$(mktemp -d); export TMPDIR
trap 'rm -rf "$TMPDIR"' EXIT
fails=0

check() { # <name> <expected text, empty for silence> <actual>
  if [[ -z $2 && -z $3 ]] || [[ -n $2 && $3 == *"$2"* && $3 != *"exit code"* ]]; then echo "ok   $1"
  else echo "FAIL $1: expected [$2], got [$3]"; fails=1; fi
}

claude() { # <cached tokens> [fields before the window size] [fields after it]
  printf '%s\n' "{\"type\":\"assistant\",\"isSidechain\":false,\"message\":{\"usage\":{\"input_tokens\":2,\"cache_creation_input_tokens\":1000,\"cache_read_input_tokens\":$1,\"output_tokens\":5}}}" \
    '{"type":"assistant","isSidechain":true,"message":{"usage":{"input_tokens":990000}}}' \
    '{"type":"user","toolUseResult":{"usage":{"input_tokens":990000}}}' "{\"type\":\"user\",\"content\":\"${long_text:0:100000}\"}" >"$TMPDIR/claude.jsonl"
  echo "{\"transcript_path\":\"$TMPDIR/claude.jsonl\",${2}\"context_window\":{\"context_window_size\":1000000}${3}}" | bash "$hook" 2>&1 || echo "exit code $?"
}

codex() { # <event> <prompt>
  echo "{\"transcript_path\":\"$TMPDIR/codex.jsonl\",\"hook_event_name\":\"$1\",\"prompt\":\"$2\"}" | bash "$hook" --codex 2>&1 || echo "exit code $?"
}

long_text=$(printf '%0300000d' 0)

check "below 40%" "" "$(claude 390000)"
check "40%, cache tokens counted" "40% used. Plan the handoff" "$(claude 399000)"
check "40% only once" "" "$(claude 500000)"
check "subagent call" "" "$(claude 700000 '"agent_id":"a",')"
check "60%" "60% used. Hand off now" "$(claude 600000)"
check "61% is silent" "" "$(claude 612000)"
check "62% repeats" "62% used. Hand off now" "$(claude 625000)"
check "long fields around the window size" "64% used" "$(claude 645000 "\"cwd\":\"${long_text:0:1000}\"," ",\"tool_response\":\"$long_text\"")"
check "after compaction" "" "$(claude 30000)"
check "40% again after compaction" "Plan the handoff" "$(claude 410000)"

echo '{"payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":9000000},"last_token_usage":{"input_tokens":400000,"cached_input_tokens":390000},"model_context_window":828400}}}' >"$TMPDIR/codex.jsonl"
check "Codex, no coordinator" "" "$(codex UserPromptSubmit 'review orca-coordinator:coordinator'; codex PostToolUse)"
# shellcheck disable=SC2016
check "Codex coordinator" "48% used. Plan the handoff" "$(codex UserPromptSubmit '$orca-coordinator:coordinator do it'; codex PostToolUse)"
# shellcheck disable=SC2016
check "Codex, second coordinator prompt" "" "$(codex UserPromptSubmit '$orca-coordinator:coordinator more'; codex PostToolUse)"

check "state cannot be saved" "" "$(echo "{\"transcript_path\":\"$TMPDIR/claude.jsonl\",\"context_window\":{\"context_window_size\":1000}}" | TMPDIR=/nonexistent bash "$hook" 2>&1)"
check "missing transcript" "" "$(echo '{"transcript_path":"/none"}' | bash "$hook" 2>&1)"
check "invalid input" "" "$(echo 'x' | bash "$hook" 2>&1)"
exit $fails
