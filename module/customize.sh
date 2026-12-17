# Magisk installer hook
[ "$BOOTMODE" = "true" ] || abort "Install from the Magisk app."
[ "$API" -ge 35 ] || abort "Built for Android 16 (ZUI 17.5)."
if [ ! -f "$MODPATH/system/priv-app/LawnchairNightly/LawnchairNightly.apk" ]; then
  abort "Patched Lawnchair APK missing: use the release zip, or run patch/patch-lawnchair.sh first."
fi
ui_print "- Lawnchair (navbar-unification OFF) -> /system/priv-app"
ui_print "- Recents overlay -> /product/overlay"
ui_print "! If an unpatched Lawnchair nightly is installed, run after reboot:"
ui_print "!   pm uninstall-system-updates app.lawnchair.nightly"
set_perm_recursive "$MODPATH" 0 0 0755 0644
