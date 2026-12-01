#!/bin/sh
set -eu
host=localhost
if [ "$PLATFORM_NAME" = iphoneos ]; then
    host="$(/usr/sbin/scutil --get LocalHostName).local"
fi
printf '%s' "$host" > "$SCRIPT_OUTPUT_FILE_0"
