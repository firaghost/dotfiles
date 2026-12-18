#!/usr/bin/env bash
# Lets Claude Code's "can I run this?", its questions and its plans be answered from the notch.
# "Not now", or no answer in time: no output, and Claude asks the usual way.
input=$(cat)
id=$(date +%s%N)
dir="${XDG_RUNTIME_DIR:-/tmp}/buddy"
send() { qs -c ii ipc call buddy event "$1" >/dev/null 2>&1; }
json=$(jq -c --arg id "$id" '{event: "PermissionRequest", id: $id, session: .session_id, cwd, tool: .tool_name,
  said: ((.tool_input.description // "") | tostring | .[0:80]),
  questions: (if .tool_name == "AskUserQuestion" then .tool_input.questions else null end),
  detail: ((.tool_input // {}) as $i | if $i.command then $i.command elif $i.plan then $i.plan
    elif $i.file_path then $i.file_path elif $i.url then $i.url else ($i | tostring) end | tostring | .[0:1500])}' <<<"$input") || exit 0
send "$json" || exit 0 # The shell is not running: nobody to ask
tool=$(jq -r .tool_name <<<"$input")
waits=240 # A minute for a yes or no; questions and plans need reading, so two
[ "$tool" = AskUserQuestion ] || [ "$tool" = ExitPlanMode ] && waits=480
for _ in $(seq $waits); do [ -f "$dir/$id" ] && break; sleep 0.25; done
answer=$(cat "$dir/$id" 2>/dev/null)
rm -f "$dir/$id"
send "{\"event\":\"PermissionDone\",\"id\":\"$id\",\"session\":\"-\"}"
case $answer in
allow) # Plans (ExitPlanMode) only go ahead with their input sent back, and for anything else it is the same input
    jq -c '{hookSpecificOutput: {hookEventName: "PermissionRequest", decision: {behavior: "allow", updatedInput: .tool_input}}}' <<<"$input" ;;
deny) echo '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"deny","message":"The user said no from the notch."}}}' ;;
"{"*) # Answers to Claude's questions: { "question text": "chosen label(s)" }
    jq -c --argjson answers "$answer" '{hookSpecificOutput: {hookEventName: "PermissionRequest",
      decision: {behavior: "allow", updatedInput: (.tool_input + {answers: $answers})}}}' <<<"$input" ;;
esac
exit 0
