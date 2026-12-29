#!/bin/bash
# Русская установка Chat Marker. Сам установщик один на оба языка, здесь только выбор языка.
#
#   curl -fsSL https://raw.githubusercontent.com/abdurahhiimov/chat-marker-en/main/ru/install.sh | bash
export CHATMARKER_LANG=ru
SELF="${BASH_SOURCE[0]:-}"
LOCAL="$(cd "$(dirname "${SELF:-.}")/.." 2>/dev/null && pwd)/install.sh"
if [ -n "$SELF" ] && [ -f "$SELF" ] && [ -f "$LOCAL" ]; then exec bash "$LOCAL"; fi
curl -fsSL https://raw.githubusercontent.com/abdurahhiimov/chat-marker-en/main/install.sh | bash
