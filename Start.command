#!/bin/zsh
set -eu
cd "$(dirname "$0")"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
if ! command -v node >/dev/null || ! command -v cloudflared >/dev/null; then
  echo 'Установите Node.js и cloudflared по инструкции в README.md'
  read -r '?Enter для выхода '
  exit 1
fi
echo 'Открываем временный туннель Cloudflare для зрителей. Для выхода нажмите Ctrl+C.'
exec node server.mjs --public
