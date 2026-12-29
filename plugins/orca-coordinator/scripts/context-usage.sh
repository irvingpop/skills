#!/bin/bash
# PostToolUse hook: tells the coordinator how full its context window is, at 40%,
# then at 60% and every 2% after that. Usage comes from the end of the transcript.
# It runs after every tool call, so keep it fast, and exit 0 silently on any problem.
# Must run on bash 3.2 (macOS).

plan_at=40
handoff_at=60
export LC_ALL=C

# The fields used here come before the tool output, which can be large.
input=$(head -c 4000; cat >/dev/null)

# Both set $value instead of printing it, because each $(...) costs a process.
get_string() { # <name> <json>
  local re="\"$1\"[[:space:]]*:[[:space:]]*\"([^\"]*)\""
  value=""
  [[ $2 =~ $re ]] && value=${BASH_REMATCH[1]}
}

get_number() { # <name> <json>: 0 if missing
  local re="\"$1\"[[:space:]]*:[[:space:]]*([0-9]+)"
  value=0
  [[ $2 =~ $re ]] && value=${BASH_REMATCH[1]}
}

save_level() { { echo "$1" >"$state"; } 2>/dev/null; }

[[ $input == *'"agent_id"'* ]] && exit 0 # a subagent's tool call
get_string transcript_path "$input"
transcript=$value
[[ -n $transcript ]] || exit 0
state="${TMPDIR:-/tmp}/coordinator-context-${transcript##*/}"

# Plugin hooks run in every session, so a prompt that starts the coordinator turns this on.
# The state file keeps it on when the session is resumed. (Hooks in the skill's own
# frontmatter would be lost then, and Orca resumes idle chats by itself.)
get_string hook_event_name "$input"
if [[ $value == UserPromptSubmit ]]; then
  # On the first prompt of a session, the transcript file does not exist yet.
  prompt=${input#*\"prompt\"}
  [[ $prompt == *[/\$]orca-coordinator:coordinator* || $prompt =~ ^[[:space:]]*:[[:space:]]*\"/coordinator[\"[:space:]] ]] &&
    [[ ! -e $state ]] && save_level 0
  exit 0
fi
[[ -e $state && -f $transcript ]] || exit 0

# shortcut: reads only the last 256 KB; a larger last entry (an image) skips one check.
entry=$(tail -c 262144 "$transcript" |
  grep -E '"type":"(assistant|token_count)"' |
  grep -v '"isSidechain":true' | tail -n 1)

if [[ $entry == *'"last_token_usage":'* ]]; then # Codex: input_tokens includes the cache
  usage=${entry#*\"last_token_usage\":}
  get_number input_tokens "$usage"
  used=$value
  get_number model_context_window "$usage"
  window=$value
else # Claude Code
  usage=${entry#*\"usage\":}
  used=0
  for field in input_tokens cache_creation_input_tokens cache_read_input_tokens; do
    get_number "$field" "${usage%%\}*}"
    used=$((used + value))
  done
  get_number context_window_size "$input"
  window=$value
fi
((used > 0 && window > 0)) || exit 0

percent=$((100 * used / window))
if ((percent < plan_at)); then level=0
elif ((percent < handoff_at)); then level=$plan_at
else level=$((percent - percent % 2)); fi

previous=0
[[ -f $state ]] && read -r previous <"$state"
[[ $previous =~ ^[0-9]+$ ]] || previous=0
((level == previous)) && exit 0
save_level "$level" || exit 0 # without saved state, the message would repeat on every call
((level > previous)) || exit 0 # usage fell, for example after a compaction

action="Plan the handoff"
((level >= handoff_at)) && action="Hand off now"
printf '{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":"Context window %d%% used. %s: follow \\"Handoff and resume\\" in the coordinator skill."}}\n' "$percent" "$action"
exit 0
