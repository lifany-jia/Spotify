#!/bin/sh
set -eu

# Xcode launched from Finder does not inherit the terminal's Node search path.
export PATH="/usr/local/bin:/opt/homebrew/bin:$PATH"
api_dir="$HOME/Developer/ncm-api/node_modules/@neteasecloudmusicapienhanced/api"
port_open() { /usr/bin/nc -z -w 1 localhost 3000 >/dev/null 2>&1; }

if port_open; then exit 0; fi
cd "$api_dir"
command -v node >/dev/null || { echo "未找到 Node.js，无法启动网易云 API" >&2; exit 1; }
PORT=3000 nohup node app.js </dev/null >/dev/null 2>&1 &
api_pid=$!
for attempt in 1 2 3 4 5 6 7 8 9 10; do
    if port_open; then exit 0; fi
    kill -0 "$api_pid" 2>/dev/null || break
    sleep 1
done
echo "网易云 API 未能在 localhost:3000 启动" >&2
exit 1
