#!/usr/bin/env bash
# Build the flashable Magisk module zip (run patch/patch-lawnchair.sh first).
set -euo pipefail
cd "$(dirname "$0")/module"
[ -f system/priv-app/LawnchairNightly/LawnchairNightly.apk ] || { echo "run patch/patch-lawnchair.sh first"; exit 1; }
rm -f ../lawnchair-recents-tb311fu.zip
zip -r9 ../lawnchair-recents-tb311fu.zip . -x '*.gitkeep'
echo "built ../lawnchair-recents-tb311fu.zip"
