#!/usr/bin/env bash
# Patch a Lawnchair 16-dev nightly APK so it never creates its own TYPE_NAVIGATION_BAR window
# (FeatureFlags.ENABLE_TASKBAR_NAVBAR_UNIFICATION -> false), re-sign it, and drop it into the module.
# Usage: patch/patch-lawnchair.sh Lawnchair-16-dev-nightly.apk
# Needs: java 17+, apktool.jar and uber-apk-signer.jar in $TOOLS (default ./tools).
set -euo pipefail
IN=$(readlink -f "${1:?usage: $0 <Lawnchair.apk>}")
HERE=$(cd "$(dirname "$0")/.." && pwd)
TOOLS=${TOOLS:-$HERE/tools}
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
for j in apktool.jar uber-apk-signer.jar; do
  [ -f "$TOOLS/$j" ] || { echo "missing $TOOLS/$j (see README: Tools)"; exit 1; }
done

java -jar "$TOOLS/apktool.jar" d -r -f -o "$WORK/src" "$IN"          # -r: leave resources untouched
F="$WORK/src/smali/com/android/launcher3/config/FeatureFlags.smali"
[ -f "$F" ] || F=$(grep -rl "ENABLE_TASKBAR_NAVBAR_UNIFICATION:Z" "$WORK"/src/smali*/com/android/launcher3/config/ | head -1)
grep -q "sput-boolean v1, Lcom/android/launcher3/config/FeatureFlags;->ENABLE_TASKBAR_NAVBAR_UNIFICATION:Z" "$F" \
  || { echo "pattern not found - Lawnchair changed, patch by hand"; exit 1; }
sed -i 's#^\(\s*\)sput-boolean \([vp][0-9]*\), Lcom/android/launcher3/config/FeatureFlags;->ENABLE_TASKBAR_NAVBAR_UNIFICATION:Z#\1const/4 \2, 0x0\n\n&#' "$F"
grep -B2 "ENABLE_TASKBAR_NAVBAR_UNIFICATION:Z" "$F" | grep -m1 "const/4 v1, 0x0" >/dev/null

java -jar "$TOOLS/apktool.jar" b -o "$WORK/unsigned.apk" "$WORK/src"
java -jar "$TOOLS/uber-apk-signer.jar" -a "$WORK/unsigned.apk" -o "$WORK/signed"
OUT="$HERE/module/system/priv-app/LawnchairNightly/LawnchairNightly.apk"
mkdir -p "$(dirname "$OUT")"
cp "$WORK"/signed/*-aligned-*Signed.apk "$OUT"
echo "Patched APK -> $OUT"
