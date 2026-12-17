#!/system/bin/sh
# Static RRO + systemized Lawnchair do all the work from boot. This only logs the result.
until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 2; done
log -t LawnchairRecents "recents: $(cmd overlay lookup android android:string/config_recentsComponentName)"
