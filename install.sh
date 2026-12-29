#!/bin/bash
# Chat Marker installer for macOS.
#
#   curl -fsSL https://raw.githubusercontent.com/abdurahhiimov/chat-marker-en/main/install.sh | bash
#
# or, if you already downloaded the folder:  bash install.sh
#
# Options, set before the command:
#   CHATMARKER_LANG=ru              Russian interface and folder names
#   CHATMARKER_ROOT="/any/folder"   keep the library somewhere else
#
# Needs nothing up front: if there's no python on the mac, it installs its own, into
# its own folder, without brew and without an admin password. Running it again is safe.

set -uo pipefail

REPO="abdurahhiimov/chat-marker-en"
REPO_TAR="https://github.com/$REPO/archive/refs/heads/main.tar.gz"
RAW="https://raw.githubusercontent.com/$REPO/main"

APP_HOME="$HOME/.chatmarker"
VISIBLE="$HOME/Documents/Chat Marker"
CLAUDE_CFG="$HOME/Library/Application Support/Claude/claude_desktop_config.json"

UILANG="${CHATMARKER_LANG:-}"
[ -z "$UILANG" ] && [ -s "$APP_HOME/lang.txt" ] && UILANG="$(head -n1 "$APP_HOME/lang.txt")"
[ "$UILANG" = "ru" ] || UILANG="en"
export CHATMARKER_LANG="$UILANG"

# t "English" "Русский": both languages next to each other, so they can't drift apart
t()    { if [ "$UILANG" = "ru" ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }
say()  { printf "\n\033[1m%s\033[0m\n" "$*"; }
ok()   { printf "  \033[32m✓\033[0m %s\n" "$*"; }
warn() { printf "  \033[33m•\033[0m %s\n" "$*"; }
die()  { printf "\n\033[31m✗ %s\033[0m\n\n" "$*"; exit 1; }

[ "$(uname)" = "Darwin" ] || [ -n "${CHATMARKER_TEST:-}" ] || die "$(t \
  "This script is for macOS. On Windows and Linux only the browser part works." \
  "Скрипт для macOS. На Windows и Linux работает только браузерная часть.")"

printf "\n\033[1mChat Marker\033[0m: %s\n" "$(t "install" "установка")"
printf "%s\n" "$(t "Takes a minute or two. You won't need an admin password." "Займёт минуту-две. Пароль администратора не понадобится.")"

# ------------------------------------------------------------------ 0. where the files come from

KIT=""
SELF="${BASH_SOURCE[0]:-}"
if [ -n "$SELF" ] && [ -f "$SELF" ]; then
  D="$(cd "$(dirname "$SELF")" && pwd)"
  [ -f "$D/chat-marker.user.js" ] && KIT="$D"
fi

CLEANUP=""
if [ -z "$KIT" ]; then
  say "0. $(t "Downloading the files" "Качаю файлы")"
  TMP="$(mktemp -d)" || die "$(t "Couldn't create a temporary folder." "Не смог создать временную папку.")"
  CLEANUP="$TMP"
  if curl -fsSL "$REPO_TAR" | tar xz -C "$TMP" 2>/dev/null; then
    KIT="$(find "$TMP" -maxdepth 2 -name chat-marker.user.js -print -quit)"
    KIT="$(dirname "$KIT")"
  fi
  [ -n "$KIT" ] && [ -f "$KIT/chat-marker.user.js" ] || die "$(t "Couldn't download the files. Check your internet and try again." "Не смог скачать файлы. Проверь интернет и попробуй ещё раз.")"
  ok "$(t "Downloaded" "Скачано")"
fi

cleanup() { [ -n "$CLEANUP" ] && rm -rf "$CLEANUP"; }
trap cleanup EXIT

mkdir -p "$APP_HOME"

# Somebody may have edited the installed files by hand. We remember the checksums
# of what we put in, and if they differ now, we ask before replacing.
SUMS="$APP_HOME/installed.sha256"
if [ -s "$SUMS" ] && ! (cd "$APP_HOME" && shasum -a 256 -c "$SUMS" >/dev/null 2>&1); then
  BACKUP="$APP_HOME/backup-$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$BACKUP"
  cp "$APP_HOME"/*.py "$APP_HOME"/*.sh "$APP_HOME"/*.js "$BACKUP/" 2>/dev/null
  warn "$(t "The installed files were changed by hand. A copy is in $BACKUP" "Установленные файлы правили руками. Копия лежит в $BACKUP")"
  ANSWER=""
  if [ -z "${CHATMARKER_FORCE:-}" ]; then
    { printf "  %s [y/N] " "$(t "Replace them with the new version?" "Заменить их новой версией?")" > /dev/tty; read -r ANSWER < /dev/tty; } 2>/dev/null
    case "$ANSWER" in
      y|Y|yes|д|Д|да) ;;
      *) die "$(t "Stopped, nothing was replaced. To replace anyway: CHATMARKER_FORCE=1 bash ~/.chatmarker/update.sh" \
                  "Остановился, ничего не заменил. Заменить всё равно: CHATMARKER_FORCE=1 bash ~/.chatmarker/update.sh")" ;;
    esac
  fi
fi

# ------------------------------------------------------------------ 1. python

say "1. $(t "Python" "Питон")"

py_ok() { [ -x "$1" ] && "$1" -c 'import sys;sys.exit(0 if sys.version_info>=(3,10) else 1)' >/dev/null 2>&1; }

PY=""
# We only touch the system python3 if the developer tools are already installed:
# otherwise /usr/bin/python3 is a stub that will silently open the Xcode installer.
if xcode-select -p >/dev/null 2>&1; then
  SYS="$(command -v python3 2>/dev/null || true)"
  py_ok "$SYS" && PY="$SYS"
fi
if [ -z "$PY" ]; then
  for c in /opt/homebrew/bin/python3 /usr/local/bin/python3 "$APP_HOME/python/bin/python3"; do
    if py_ok "$c"; then PY="$c"; break; fi
  done
fi

if [ -n "$PY" ]; then
  ok "$(t "Found python" "Нашёл питон"): $("$PY" -c 'import sys;print("%d.%d"%sys.version_info[:2])') ($PY)"
else
  warn "$(t "No python here. Installing a separate one into $APP_HOME, the system isn't touched" "Питона нет. Ставлю отдельный в $APP_HOME, систему не трогаю")"
  UV="$APP_HOME/bin/uv"
  if [ ! -x "$UV" ]; then
    curl -LsSf https://astral.sh/uv/install.sh \
      | env UV_INSTALL_DIR="$APP_HOME/bin" UV_NO_MODIFY_PATH=1 sh >/dev/null 2>&1
  fi
  [ -x "$UV" ] || die "$(t "Couldn't download the python installer. Check your internet and run it again. If that doesn't help, install python from python.org and start over." \
    "Не смог скачать установщик питона. Проверь интернет и запусти ещё раз. Если не помогает, поставь питон с python.org и начни заново.")"

  # Keep python inside our own folder: uninstalling wipes it all in one move
  # and doesn't touch anything system-wide.
  export UV_PYTHON_INSTALL_DIR="$APP_HOME/python"
  "$UV" python install 3.12 >/dev/null 2>&1
  PY="$("$UV" python find 3.12 2>/dev/null || true)"
  if ! py_ok "$PY"; then
    for c in "$APP_HOME"/python/*/bin/python3; do py_ok "$c" && PY="$c" && break; done
  fi
  py_ok "$PY" || die "$(t "Python downloaded but won't run. See what this says:" "Питон скачался, но не запускается. Посмотри, что пишет:") $UV python install 3.12"
  ok "$(t "Python 3.12 installed, for Chat Marker only" "Питон 3.12 поставлен, только для Chat Marker")"
fi

# ------------------------------------------------------------------ 2. environment

say "2. $(t "Working environment" "Рабочее окружение")"

for f in library.py highlights_mcp.py uninstall.sh; do
  cp "$KIT/scripts/$f" "$APP_HOME/" || die "$(t "Couldn't copy $f" "Не смог скопировать $f")"
done
cp "$KIT/chat-marker.user.js" "$KIT/chat-marker-pdf.user.js" "$APP_HOME/"
printf '%s\n' "$UILANG" > "$APP_HOME/lang.txt"

VPY="$APP_HOME/venv/bin/python"
if [ ! -x "$VPY" ]; then
  "$PY" -m venv "$APP_HOME/venv" >/dev/null 2>&1 || die "$(t "Couldn't create the environment in" "Не смог создать окружение в") $APP_HOME/venv"
fi
"$VPY" -m pip install --quiet --upgrade pip >/dev/null 2>&1

# mcp 2.x moved the API (mcp.server.fastmcp is gone), so we stay on 1.x
if "$VPY" -m pip install --quiet openpyxl python-docx "mcp[cli]>=1.2,<2" >/dev/null 2>&1; then
  ok "$(t "Libraries installed" "Библиотеки поставлены")"
else
  warn "$(t "Not everything installed. The spreadsheet, .docx files or the AI connection may not work. By hand:" "Не всё поставилось. Таблица, .docx или связь с ИИ могут не работать. Руками:")"
  warn "$VPY -m pip install openpyxl python-docx 'mcp[cli]>=1.2,<2'"
fi

# Versions up to 1.2.1 had a background helper that watched Downloads. macOS didn't
# let it in, so it's gone: the library now refreshes while your AI app is open.
OLD_AGENT="$HOME/Library/LaunchAgents/com.chatmarker.sync.plist"
if [ -f "$OLD_AGENT" ]; then
  launchctl bootout "gui/$(id -u)/com.chatmarker.sync" >/dev/null 2>&1
  launchctl unload "$OLD_AGENT" >/dev/null 2>&1
  rm -f "$OLD_AGENT"
  rm -rf "$HOME/Applications/ChatMarker Sync.app"
  ok "$(t "Removed the old background helper" "Убрал старого фонового помощника")"
fi
rm -f "$APP_HOME/sync-downloads.sh" "$APP_HOME/fix-agent.sh" "$APP_HOME/diagnose-agent.sh" "$APP_HOME/sync.log"

# ------------------------------------------------------------------ 3. where the library lives

say "3. $(t "Library folder" "Папка библиотеки")"

OLD_ROOT=""
[ -s "$APP_HOME/root.txt" ] && OLD_ROOT="$(head -n1 "$APP_HOME/root.txt")"
ROOT="${CHATMARKER_ROOT:-}"
if [ -z "$ROOT" ]; then
  case "$OLD_ROOT" in
    ""|*"/CloudStorage/GoogleDrive-"*|"$HOME/Google Drive/"*) ROOT="$HOME/AI Highlights" ;;
    *) ROOT="$OLD_ROOT" ;;        # a folder of your own choice stays yours
  esac
fi
printf '%s\n' "$ROOT" > "$APP_HOME/root.txt"

if CHATMARKER_ROOT="$ROOT" "$VPY" "$APP_HOME/library.py" --no-ingest >/dev/null 2>&1; then
  ok "$(t "Library" "Библиотека"): $ROOT"
else
  warn "$(t "Couldn't create the folder, check that you can write to" "Не смог создать папку, проверь доступ к") $ROOT"
fi
if [ -n "$OLD_ROOT" ] && [ "$OLD_ROOT" != "$ROOT" ]; then
  warn "$(t "Your old library stays where it was, untouched:" "Старая библиотека осталась на месте, я её не трогал:")"
  warn "$OLD_ROOT"
  warn "$(t "To go on using it instead of a new one:" "Чтобы продолжать с ней, а не с новой:")"
  warn "CHATMARKER_ROOT=\"$OLD_ROOT\" bash ~/.chatmarker/update.sh"
fi

# ------------------------------------------------------------------ 4. the visible folder

say "4. $(t "The 'Chat Marker' folder in Documents" "Папка «Chat Marker» в Документах")"

mkdir -p "$VISIBLE"
if [ "$UILANG" = "ru" ]; then
  VIEWER="Просмотр выдержек.html"; MANUAL="Chat Marker — мануал.html"; README="Прочти меня.txt"; REFRESH="Обновить библиотеку.command"
  cp "$KIT/ru/$VIEWER" "$KIT/ru/docs/$MANUAL" "$VISIBLE/" 2>/dev/null
else
  VIEWER="Highlights Viewer.html"; MANUAL="Chat Marker — manual.html"; README="Read me.txt"; REFRESH="Refresh library.command"
  cp "$KIT/$VIEWER" "$KIT/docs/$MANUAL" "$VISIBLE/" 2>/dev/null
fi

cat > "$VISIBLE/$REFRESH" <<EOF
#!/bin/bash
"$VPY" "$APP_HOME/library.py"
open "$ROOT"
EOF
chmod +x "$VISIBLE/$REFRESH"

cat > "$VISIBLE/$README" <<EOF
Chat Marker

$VIEWER
    $(t "Open it and drop highlights.json from Downloads inside. Needs nothing installed." "Открой и перетащи внутрь highlights.json из «Загрузок». Ничего не требует.")
$REFRESH
    $(t "Double-click to move fresh exports into the library and open it." "Двойной клик: свежие выгрузки уезжают в библиотеку, и она открывается.")
$MANUAL
    $(t "The long version: what it can do and how to use it." "Подробно: что умеет и как пользоваться.")

$(t "Library" "Библиотека"): $ROOT
$(t "Update" "Обновить"): bash ~/.chatmarker/update.sh
$(t "Remove" "Удалить"): bash ~/.chatmarker/uninstall.sh
$(t "Something's off" "Что-то не так"): ~/.chatmarker/venv/bin/python ~/.chatmarker/library.py --check
EOF
ok "$VISIBLE"

# ------------------------------------------------------------------ 5. AI apps

say "5. $(t "AI apps" "Приложения с ИИ")"

CLAUDE_CFG="$CLAUDE_CFG" APP_HOME="$APP_HOME" ROOT="$ROOT" "$VPY" <<'PYEOF'
import json, os, shutil, time
from pathlib import Path

app, root, home = os.environ["APP_HOME"], os.environ["ROOT"], str(Path.home())
cfg_path = Path(os.environ["CLAUDE_CFG"])
ru = os.environ.get("CHATMARKER_LANG") == "ru"
say = lambda mark, en, r: print(f"  {mark} {r if ru else en}")
OK, WARN = "\033[32m✓\033[0m", "\033[33m•\033[0m"

server = {
    "command": f"{app}/venv/bin/python",
    "args": [f"{app}/highlights_mcp.py"],
    "env": {"CHATMARKER_ROOT": root},
}
# the same settings for any other app that can start a local MCP server
(Path(app) / "mcp.json").write_text(json.dumps({"mcpServers": {"highlights": server}}, ensure_ascii=False, indent=2), encoding="utf-8")

if not cfg_path.parent.is_dir():
    say(WARN, "Claude Desktop isn't installed, skipping it.", "Claude Desktop не установлен, пропускаю.")
else:
    cfg = {}
    try:
        if cfg_path.exists() and cfg_path.read_text(encoding="utf-8").strip():
            cfg = json.loads(cfg_path.read_text(encoding="utf-8"))
        assert isinstance(cfg, dict) and isinstance(cfg.setdefault("mcpServers", {}), dict)
    except Exception:
        say(WARN, f"Can't read Claude's settings, so I didn't change them. Add the server by hand from {app}/mcp.json",
                  f"Не читаются настройки Claude, поэтому я их не менял. Добавь сервер руками из {app}/mcp.json")
    else:
        if cfg_path.exists():
            shutil.copy2(cfg_path, f"{cfg_path}.backup-{time.strftime('%Y%m%d-%H%M%S')}")
        # folders the user added by hand stay; the inbox of a previous library doesn't
        old = ((cfg["mcpServers"].get("highlights") or {}).get("env") or {}).get("HIGHLIGHTS_PATH", "")
        required = [f"{root}/00 Inbox", f"{home}/Downloads"]
        extras = [p for p in dict.fromkeys(x.strip() for x in old.split(":"))
                  if p and p not in required and not p.endswith("/00 Inbox")]
        if extras:
            server = {**server, "env": {**server["env"], "HIGHLIGHTS_PATH": ":".join(required + extras)}}
        cfg["mcpServers"]["highlights"] = server
        cfg_path.write_text(json.dumps(cfg, ensure_ascii=False, indent=2), encoding="utf-8")
        say(OK, "Connected to Claude Desktop, other servers untouched", "Подключено к Claude Desktop, чужие серверы не тронуты")
say(OK, f"Settings for other AI apps: {app}/mcp.json", f"Настройки для других приложений с ИИ: {app}/mcp.json")
PYEOF

# ------------------------------------------------------------------ 6. hotkey

say "6. $(t "Capture from any app (Word, PowerPoint, Preview and the rest)" "Захват из любых программ (Word, PowerPoint, «Просмотр» и другие)")"

if [ -d "/Applications/Hammerspoon.app" ] || [ -d "$HOME/Applications/Hammerspoon.app" ]; then
  mkdir -p "$HOME/.hammerspoon"
  cp "$KIT/extras/hammerspoon/chatmarker.lua" "$HOME/.hammerspoon/chatmarker.lua" 2>/dev/null
  INIT="$HOME/.hammerspoon/init.lua"
  touch "$INIT"
  grep -q 'chatmarker' "$INIT" || printf '\nrequire("chatmarker")\n' >> "$INIT"
  ok "$(t "Hammerspoon configured. Open it and hit Reload Config" "Hammerspoon настроен. Открой его и нажми Reload Config")"
  warn "$(t "It'll ask for Accessibility. Without that the hotkeys stay silent" "Он попросит «Универсальный доступ». Без этого хоткеи молчат")"
else
  warn "$(t "Hammerspoon isn't installed. With it, one hotkey (⌃⌥⌘1…4) saves selected text from any app." "Hammerspoon не установлен. С ним один хоткей (⌃⌥⌘1…4) сохраняет выделенный текст из любой программы.")"
  warn "$(t "Get it at hammerspoon.org, then run: bash ~/.chatmarker/update.sh" "Скачай на hammerspoon.org, потом запусти: bash ~/.chatmarker/update.sh")"
fi

# ------------------------------------------------------------------ 7. update and uninstall

cat > "$APP_HOME/update.sh" <<EOF
#!/bin/bash
# Updates Chat Marker to the latest version. The language and the folder stay as they are.
curl -fsSL $RAW/install.sh | bash
EOF
chmod +x "$APP_HOME/update.sh" "$APP_HOME/uninstall.sh"
(cd "$APP_HOME" && shasum -a 256 library.py highlights_mcp.py uninstall.sh update.sh > "$SUMS")

# ------------------------------------------------------------------ wrap-up

SCRIPT_URL="$RAW/chat-marker.user.js"
[ "$UILANG" = "ru" ] && SCRIPT_URL="$RAW/ru/chat-marker.user.js"

if [ "$UILANG" = "ru" ]; then cat <<EOF

────────────────────────────────────────────────────────────
Готово. Остался браузер, это руками за минуту.

1. Поставь Tampermonkey: https://www.tampermonkey.net
2. Правый клик по его иконке → Управление расширением →
   включи «Разрешить пользовательские скрипты».
3. Открой эти две ссылки и нажми «Установить» на каждой:
   $SCRIPT_URL
   $RAW/chat-marker-pdf.user.js
4. Открой любую статью и перезагрузи страницу. Выдели текст,
   и всплывёт панель с цветами. На PDF появится жёлтая кнопка.
5. Если пользуешься Claude Desktop, перезапусти его через Cmd+Q
   и спроси: «покажи статистику по моим выдержкам».
EOF
else cat <<EOF

────────────────────────────────────────────────────────────
Done. Only the browser is left, a minute by hand.

1. Install Tampermonkey: https://www.tampermonkey.net
2. Right-click its icon → Manage extension →
   turn on "Allow User Scripts".
3. Open these two links and press Install on each:
   $SCRIPT_URL
   $RAW/chat-marker-pdf.user.js
4. Open any article and reload the page. Select some text and
   a panel with colors pops up. PDFs get a yellow button.
5. If you use Claude Desktop, restart it with Cmd+Q and ask:
   "show me the stats on my highlights".
EOF
fi
printf "\n%s: %s\n%s: %s\n\n" "$(t "Your folder" "Твоя папка")" "$VISIBLE" "$(t "Library" "Библиотека")" "$ROOT"

[ -z "${CHATMARKER_TEST:-}" ] && open "$VISIBLE" 2>/dev/null
exit 0
