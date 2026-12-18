#!/usr/bin/env bash
# Tells the notch buddy what Claude Code is doing. Quick, and never in Claude's way.
json=$(jq -c --arg entry "${CLAUDE_CODE_ENTRYPOINT:-cli}" '{event: .hook_event_name, session: .session_id, cwd, transcript: .transcript_path, entry: $entry, tool: .tool_name, kind: .notification_type,
  said: ((.tool_input.description // "") | tostring | .[0:60]),
  message: ((.error // .message // "") | tostring | .[0:80]),
  detail: ((.tool_input // {}) as $i
    | if $i.file_path then ($i.file_path | split("/") | last)
      elif $i.command then $i.command elif $i.query then $i.query elif $i.url then $i.url
      elif $i.pattern then $i.pattern elif $i.description then $i.description else "" end
    | tostring | gsub("\\s+"; " ") | .[0:60])}' 2>/dev/null) || exit 0
qs -c ii ipc call buddy event "$json" >/dev/null 2>&1 &
exit 0
