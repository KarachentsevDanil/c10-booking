#!/bin/bash
# .claude/hooks/lint-edited.sh
log() { echo "$(date +%H:%M:%S)  $1" >> "$(git rev-parse --git-dir)/hooks.log"; }
file=$(jq -r '.tool_input.file_path')

case "$file" in
  *.ts|*.tsx) ;;
  *) exit 0 ;;
esac

if ! out=$(npx eslint "$file" 2>&1); then
  log "PostToolUse  eslint $(basename "$file"): ЧЕРВОНЕ"
  echo "$out" >&2
  exit 2
fi
log "PostToolUse  eslint $(basename "$file"): зелене"
exit 0
