#!/bin/bash
# .claude/hooks/verify-before-stop.sh
log() { echo "$(date +%H:%M:%S)  $1" >> "$(git rev-parse --git-dir)/hooks.log"; }
input=$(cat)

# Цей хід уже блокували — не блокуємо вдруге, інакше цикл
if [ "$(jq -r '.stop_hook_active' <<<"$input")" = "true" ]; then
  log "Stop         пропуск: цей хід уже блокували"
  exit 0
fi

# Гілка нічим не відрізняється від main — нічого перевіряти
base=$(git merge-base HEAD origin/main)
if git diff --quiet "$base" && [ -z "$(git ls-files --others --exclude-standard)" ]; then
  log "Stop         пропуск: змін немає"
  exit 0
fi

# Цей стан гілки вже був зеленим — не запускаємо вдруге
state=$( {
  git diff "$base"
  git ls-files --others --exclude-standard
  git ls-files --others --exclude-standard -z | xargs -0 cat
} 2>/dev/null | git hash-object --stdin )
cache="$(git rev-parse --git-dir)/verify-before-stop.ok"
if [ "$(cat "$cache" 2>/dev/null)" = "$state" ]; then
  log "Stop         пропуск: цей стан уже зелений"
  exit 0
fi

if ! out=$( { npm run -s typecheck && npm run -s lint && npm run -s test:unit; } 2>&1 ); then
  echo "Typecheck, lint або unit червоні:" >&2
  echo "$out" | tail -n 40 >&2
  log "Stop         typecheck, lint, unit: ЧЕРВОНЕ, блокую"
  exit 2
fi
log "Stop         typecheck, lint, unit: зелене"
echo "$state" > "$cache"
exit 0
