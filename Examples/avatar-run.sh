#!/bin/sh
# Runs a command and shows on the stage of HyprAvatar how it ended: avatar-run.sh swift build
start=$(date +%s)
"$@"
code=$?
notice=$(jq -nc --arg title "$*" --argjson code "$code" --argjson seconds "$(($(date +%s) - start))" '{
  title: $title[:120],
  text: (if $code == 0 then "Fertig nach \($seconds) s" else "Fehler \($code) nach \($seconds) s" end),
  kind: (if $code == 0 then "success" else "error" end)
}')
hyprmacctl avatar notice set "$notice" >/dev/null 2>&1
exit "$code"
