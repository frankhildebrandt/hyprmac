#!/bin/sh
# Shows on the stage of HyprAvatar when Claude Code asks for something or has finished.
# Use it as a hook for the events Notification and Stop. Every session has one notice.
notice=$(jq -c '{
  id: "claude-\(.session_id[:40])",
  title: (.cwd | split("/") | last // "Claude Code")[:120]
} + if .hook_event_name == "Stop"
  then { text: "Claude ist fertig", kind: "success", seconds: 8 }
  else { text: .message[:240], kind: "message", seconds: 60 }
end') || exit 0
hyprmacctl avatar notice set "$notice" >/dev/null 2>&1 || true
