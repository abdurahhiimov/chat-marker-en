#!/bin/bash
# Removes everything install.sh put in place. Does NOT touch the highlights library.
set -uo pipefail

APP_HOME="$HOME/.chatmarker"
CLAUDE_CFG="$HOME/Library/Application Support/Claude/claude_desktop_config.json"
UILANG="en"; [ -s "$APP_HOME/lang.txt" ] && UILANG="$(head -n1 "$APP_HOME/lang.txt")"
ROOT="$(head -n1 "$APP_HOME/root.txt" 2>/dev/null)"
t() { if [ "$UILANG" = "ru" ]; then printf '%s\n' "$2"; else printf '%s\n' "$1"; fi; }

# a helper from versions up to 1.2.1, if it's still there
PLIST="$HOME/Library/LaunchAgents/com.chatmarker.sync.plist"
if [ -f "$PLIST" ]; then
  launchctl bootout "gui/$(id -u)/com.chatmarker.sync" >/dev/null 2>&1
  launchctl unload "$PLIST" >/dev/null 2>&1
  rm -f "$PLIST"
  rm -rf "$HOME/Applications/ChatMarker Sync.app"
fi

t "Removing the server from Claude's settings…" "Убираю сервер из настроек Claude…"
# Our own python is more reliable than the system one: on a clean mac python3 is
# a stub that opens the Xcode installer instead of doing any work.
PY="$APP_HOME/venv/bin/python"
if [ -f "$CLAUDE_CFG" ] && [ -x "$PY" ]; then
  cp "$CLAUDE_CFG" "$CLAUDE_CFG.backup-$(date +%Y%m%d-%H%M%S)"
  "$PY" - "$CLAUDE_CFG" <<'PYEOF'
import json, sys
from pathlib import Path
p = Path(sys.argv[1])
try:
    cfg = json.loads(p.read_text(encoding="utf-8"))
    cfg.get("mcpServers", {}).pop("highlights", None)
except Exception:
    sys.exit(0)
p.write_text(json.dumps(cfg, ensure_ascii=False, indent=2), encoding="utf-8")
PYEOF
elif [ -f "$CLAUDE_CFG" ]; then
  t "  Couldn't do it myself, remove \"highlights\" by hand from: $CLAUDE_CFG" "  Сам не смог, убери \"highlights\" руками из: $CLAUDE_CFG"
fi

INIT="$HOME/.hammerspoon/init.lua"
if [ -f "$INIT" ]; then
  # grep -v returns 1 if no lines are left, and the file still has to be replaced
  grep -v 'require("chatmarker")' "$INIT" > "$INIT.tmp" || true
  mv "$INIT.tmp" "$INIT"
fi
rm -f "$HOME/.hammerspoon/chatmarker.lua"
rm -rf "$APP_HOME"

t "Done. What's left for you, if you want it gone:" "Готово. Осталось руками, если нужно:"
t "  · the scripts in Tampermonkey (extension icon → Dashboard)" "  · скрипты в Tampermonkey (иконка расширения → Панель управления)"
t "  · the folder Documents/Chat Marker" "  · папка «Документы/Chat Marker»"
t "  · your highlights, I didn't touch them: $ROOT" "  · твои выдержки, я их не трогал: $ROOT"
