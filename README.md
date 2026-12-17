# Lawnchair as the Recents provider on the Lenovo Tab M11 (TB311FU, ZUI 17.5 / Android 16)

> ## ⚠️ Requirements: read this first
> This is **not** a normal app install. You **must** have:
> 1. An **unlocked bootloader** (voids warranty, drops Widevine to L3, orange boot warning).
> 2. **Root with Magisk** (v20.4+; v31.1 tested). The module goes in through Magisk and puts files in `/system` and `/product`.
> 3. **Lawnchair 16-dev nightly**. Other launchers (Nova, Projectivy, etc.) **cannot** do this, because they have no Quickstep.
> 4. A PC with `adb`/`fastboot`, and comfort with the command line.
>
> Don't have root yet? Follow the [Beginner guide](#beginner-guide-from-a-stock-tablet-to-working-recents) from Step 1. Already rooted? Jump to [Step 5](#step-5-install-lawnchair-and-set-it-as-home).

A Magisk module (plus the recipe behind it) that makes **Lawnchair 16** the system **Recents / Overview** provider on the Lenovo Tab M11, while keeping **ZUI's own 3-button navigation bar**. It works in portrait, landscape and both reverse orientations, and survives reboots.

> **Tested on:** Lenovo Tab M11 **TB311FU** (POPLAR_ROW_WIFI, MediaTek MT8786 / Helio G88), **Android 16, ZUI 17.5.36.508**, Magisk v31.1, Lawnchair **16-dev nightly #5894** (`app.lawnchair.nightly`).
> Other ZUI 17 / Android 16 devices may work. Nothing else has been tested.

---

## Contents
- [What](#what)
- [Why](#why)
- [How it works](#how-it-works)
- [The problems we hit (and how each was solved)](#the-problems-we-hit-and-how-each-was-solved)
- [Requirements](#️-requirements-read-this-first)
- [Beginner guide: from a stock tablet to working Recents](#beginner-guide-from-a-stock-tablet-to-working-recents)
- [Advanced guide: build it yourself / adapt it](#advanced--tinkerer-guide-build-it-yourself--adapt-it)
- [Updating Lawnchair](#updating-lawnchair)
- [Uninstall / rollback](#uninstall--rollback)
- [Known limitations](#known-limitations)
- [Repo layout](#repo-layout)
- [Credits & licence](#credits--licence)

---

## What

ZUI only lets its own launcher drive the Recents screen. With any third-party launcher set as home, the Recents button and swipe-up give you ZUI's recents or nothing at all, and the custom launcher never gets the proper Quickstep Overview.

This module fixes that:

| Piece | Where it lands | Purpose |
|---|---|---|
| `LawnchairRecentsOverlay.apk` | `/product/overlay/` | Static framework RRO that sets `config_recentsComponentName` to `app.lawnchair.nightly/com.android.quickstep.RecentsActivity` |
| `LawnchairNightly.apk` (**patched**) | `/system/priv-app/` | Lawnchair installed as a privileged system app, with "taskbar/navbar unification" **disabled** |
| `privapp-permissions-app.lawnchair.nightly.xml` | `/system/etc/permissions/` | Allows every privileged permission Lawnchair requests (required because the ROM enforces privapp permissions) |
| `app.lawnchair.nightly-hiddenapi-package-whitelist.xml` | `/system/etc/sysconfig/` | Hidden-API exemption for Quickstep |

The result: the 3-button bar is ZUI's own, and the **□ Recents** button opens Lawnchair's Overview.

## Why

- I wanted a custom launcher on the Tab M11 without losing the Recents/Overview screen.
- [QuickSwitch](https://github.com/skittles9823/QuickSwitch) normally does this job, but its last release (4.0.3) predates Android 16. On this ROM it doesn't give a working result: see the problems below.
- Lawnchair 16 on Android 16 + ZUI needs extra steps that nobody had documented.

## How it works

1. **Recents component.** Android picks the Recents/Quickstep provider from the framework string `config_recentsComponentName`. A *static* RRO (`isStatic="true"`, priority 9999, target `android`) in `/product/overlay` replaces that string **from early boot**.
2. **Privileged Recents permissions.** The permissions Quickstep needs (`MANAGE_ACTIVITY_TASKS`, `START_TASKS_FROM_RECENTS`, `STATUS_BAR_SERVICE`, `REMOVE_TASKS`, `CONTROL_REMOTE_APP_TRANSITION_ANIMATIONS`) have protection level `signature|recents`. PackageManager grants the `recents` flag only to the package registered as Recents, and it **only accepts a system app** for that role. So Lawnchair must be systemized into `/system/priv-app`, with a privapp-permissions allowlist.
3. **No navbar collision.** Lawnchair 16 hard-codes `FeatureFlags.ENABLE_TASKBAR_NAVBAR_UNIFICATION = true` on Android 16. With it on, Lawnchair's `TouchInteractionService` creates its **own** `TYPE_NAVIGATION_BAR` window, while ZUI's SystemUI always creates `NavigationBar0`. Android only allows one, so Lawnchair crashes. A one-instruction smali patch forces the flag to `false`. Lawnchair then leaves the bar to SystemUI and acts purely as the Quickstep/Recents provider, which is how Android 13/14-era QuickSwitch setups worked.

## The problems we hit (and how each was solved)

| # | Symptom | Root cause | Fix |
|---|---|---|---|
| 1 | Bootloader unlock via ZUI's `sn.img` portal | The portal hit its daily quota | Unlocked with **mtkclient** `da seccfg unlock` (BROM/preloader). This does **not** wipe userdata |
| 2 | Lawnchair 15 beta misbehaved | Its Quickstep targets the wrong Android SDK | Use the **16-dev nightly** (`app.lawnchair.nightly`) |
| 3 | `cmd overlay fabricate` worked live, but Quickstep threw `SecurityException`s and SystemUI's `LauncherProxyService` stayed disconnected | `|recents` permissions are granted at boot; a fabricated overlay applied after boot is too late, and fabricated overlays are purged on reboot | **Static RRO** in `/product/overlay`, built and signed on the tablet with QuickSwitch's arm64 `aapt2` + `zipsigner` |
| 4 | With the overlay active from boot: still no permissions; every app tap toasted **"App isn't installed"** | `dumpsys package` → *Known Packages → Recents:* was **empty**. PackageManager ignores a non-system app as Recents. Lawnchair launched apps with remote animations it wasn't allowed to use, and the launch failed | **Systemize** Lawnchair into `/system/priv-app` + privapp-permissions XML (ROM has `ro.control_privapp_permissions=enforce`, so the allowlist must list *every* requested privileged permission or boot fails) |
| 5 | "Lawnchair has stopped": `IllegalStateException: No layoutter found` | At tablet density with 3-button nav, Lawnchair's taskbar code finds no matching layout (its `isTaskbarPresent` depends only on Lawnchair's own `enable_taskbar_on_phone` pref) | Interim: density 330 (phone-mode). Superseded by #7 |
| 6 | Gesture nav, tablet density: `ViewTreeLifecycleOwner not found` in `TaskbarView` | Lawnchair nightly tablet-taskbar bug | Avoided. Not needed with #7 |
| 7 | **3-button + landscape / any Lawnchair restart:** crash loop `BadTokenException: … another window of type 2019 already exists` | `ENABLE_TASKBAR_NAVBAR_UNIFICATION` is always `true` on Android 16 in Lawnchair (its own source carries an *LC-Note* warning about this crash with QuickSwitch). ZUI SystemUI always draws `NavigationBar0`, even at tablet density; Lawnchair tries to add a second navbar window | **Patched Lawnchair**: force the flag to `false` in `FeatureFlags.<clinit>` (see `patch/FeatureFlags.smali.diff`) and re-sign. Tried first and rejected: toggling nav mode on boot / a crash-watchdog (racy), and tablet density + Lawnchair taskbar pref (still collides) |
| 8 | Re-signed Lawnchair won't install over the original | Signature changed | `pm uninstall-system-updates app.lawnchair.nightly` removes the `/data` copy. Lawnchair's data/home layout was kept |

---

## Beginner guide: from a stock tablet to working Recents

> ⚠️ **Read before you start**
> - Unlocking the bootloader voids warranty, drops Widevine L1 → L3 (Netflix etc. in SD), and shows an orange "unlocked" warning at every boot. That warning is normal.
> - **Never relock the bootloader while rooted or modified.** That gives a *Red State* hard brick.
> - **Never take an OTA update** after this. Turn off system updates.
> - **Never erase** `nvram`, `nvdata`, `protect1`, `protect2`, `proinfo` (these hold Wi-Fi/serial calibration).
> - Back up everything you care about first. You do all of this at your own risk.

### What you need
- The tablet, a USB-C **data** cable, and a Linux PC (Ubuntu was used; Windows works for most steps with the right drivers).
- `adb` and `fastboot` (`sudo apt install adb fastboot`).
- [mtkclient](https://github.com/bkerler/mtkclient) (Python), for the unlock and a full backup.
- [Magisk](https://github.com/topjohnwu/Magisk/releases) APK (v31.1 was used).
- [Lawnchair 16-dev nightly](https://github.com/LawnchairLauncher/lawnchair/releases) APK. Use the nightly; the 15 beta does not work on Android 16.
- This repo (or its **Release zip**).

### Step 1: turn on Developer options and USB debugging
1. *Settings → About tablet* → tap **Build number** 7 times.
2. *Settings → System → Developer options* → enable **OEM unlocking** and **USB debugging**.
3. Plug into the PC and run `adb devices`. Accept the prompt on the tablet.

### Step 2: make a full backup (mtkclient)
```bash
git clone https://github.com/bkerler/mtkclient && cd mtkclient
python3 -m venv venv && . venv/bin/activate && pip install -r requirements.txt
# Get into BROM/preloader: reboot to fastboot, start mtk waiting, then let it reboot:
adb reboot bootloader
python mtk rl ~/tb311fu-backup &   # waits for the device
fastboot reboot                    # mtkclient catches the preloader as it restarts
```
Keep that backup folder safe. It is your brick-recovery copy, and it includes `init_boot_a/b`, `seccfg` and the nvram partitions.

### Step 3: unlock the bootloader (no data wipe)
```bash
python mtk da seccfg unlock        # catch preloader the same way as above
python mtk reset
```
The tablet boots with the orange warning. Your data stays.

### Step 4: root with Magisk
1. Find your active slot: `adb shell getprop ro.boot.slot_suffix` (e.g. `_b`).
2. Use the `init_boot_<slot>` image from your Step 2 backup. It must be from **your exact firmware build**.
3. Install the Magisk APK, then *Install → Select and patch a file* → choose that `init_boot` image.
4. Flash the patched image:
   ```bash
   adb pull /sdcard/Download/magisk_patched-*.img
   adb reboot bootloader
   fastboot flash init_boot_b magisk_patched-*.img   # use YOUR slot
   fastboot reboot
   ```
5. Open Magisk and confirm it shows as installed. For `adb shell su`: *Magisk → Superuser* → allow Shell, and turn off "User authentication" if `su` keeps being auto-denied.

### Step 5: install Lawnchair and set it as home
Install the Lawnchair **16-dev nightly** APK and set it as the default home app (*Settings → Apps → Default apps → Home*).

### Step 6: install this module
1. Download `lawnchair-recents-tb311fu.zip` from this repo's **Releases**.
2. *Magisk → Modules → Install from storage* → pick the zip → **don't reboot yet**.
3. Remove the store/GitHub Lawnchair copy so the patched system copy takes over (your layout stays):
   ```bash
   adb shell pm uninstall-system-updates app.lawnchair.nightly
   ```
   (If Magisk asks first, just reboot, then run that command and reboot again.)
4. Reboot.

### Step 7: choose 3-button navigation and check
- *Settings → System → Gestures/Navigation → 3-button navigation*.
- Press **□**: Lawnchair's Overview should open. Rotate the tablet and try again.
- Optional check over adb:
  ```bash
  adb shell dumpsys activity service com.android.systemui/.SystemUIService | grep -A1 "LauncherProxyService state"
  # -> isConnected=true
  ```

### Optional: display size
I run `adb shell wm density 330` (phone-style layout, larger UI) on this tablet. The final fix should not need it; the stock value is 240 (ZUI ships an override, 286 here). Change it with `adb shell wm density <n>`, or `wm density reset`.

---

## Advanced / tinkerer guide: build it yourself / adapt it

### Tools
- Java 17+
- [Apktool](https://github.com/iBotPeaches/Apktool/releases) → `tools/apktool.jar`
- [uber-apk-signer](https://github.com/patrickfav/uber-apk-signer/releases) → `tools/uber-apk-signer.jar`
- For the overlay: QuickSwitch 4.0.3's `common/aapt2_arm64-v8a` and `zipsigner` (run on-device), or a desktop `aapt2` + any signer.

### 1. Patch Lawnchair
```bash
./patch/patch-lawnchair.sh /path/to/Lawnchair-16-dev-nightly.apk
```
What it does:
1. `apktool d -r` (code only; resources stay byte-for-byte).
2. Finds `sput-boolean vX, Lcom/android/launcher3/config/FeatureFlags;->ENABLE_TASKBAR_NAVBAR_UNIFICATION:Z` and inserts `const/4 vX, 0x0` right before it. That is the whole patch (`patch/FeatureFlags.smali.diff`). Every other use of the flag reads that field, so one line covers them all.
3. `apktool b`, then `uber-apk-signer` (zipalign + v2/v3 signature, debug key). Native libs stay stored/page-aligned, as Android needs.
4. Writes the APK to `module/system/priv-app/LawnchairNightly/LawnchairNightly.apk`.

If upstream renames or moves the flag, the script stops with "pattern not found". Search the smali for `ENABLE_TASKBAR_NAVBAR_UNIFICATION` and patch by hand.

### 2. (Re)build the recents overlay
Source is in `overlay-src/`. The prebuilt APK is already in `module/system/product/overlay/`. To rebuild on the tablet:
```bash
adb push overlay-src /data/local/tmp/ovl
adb push aapt2_arm64-v8a zipsigner zipsigner-3.0-dexed.jar /data/local/tmp/ovl/
adb shell su -c 'cd /data/local/tmp/ovl && chmod 755 aapt2_arm64-v8a zipsigner && mkdir -p c &&
  ./aapt2_arm64-v8a compile --dir res -o c &&
  ./aapt2_arm64-v8a link -o unsigned.apk -I /system/framework/framework-res.apk --manifest AndroidManifest.xml c/* &&
  USER=root ./zipsigner unsigned.apk LawnchairRecentsOverlay.apk'
```
For a different launcher, change the component in `overlay-src/res/values/strings.xml` (and the package name throughout).

### 3. Regenerate the privapp allowlist (if Lawnchair adds permissions)
With `ro.control_privapp_permissions=enforce`, a missing entry can stop the device booting. Regenerate it from the APK:
```bash
aapt2 dump permissions LawnchairNightly.apk | sed -n "s/.*uses-permission: name='\(.*\)'.*/        <permission name=\"\1\"\/>/p"
```
and wrap the output in `<permissions><privapp-permissions package="app.lawnchair.nightly"> … </privapp-permissions></permissions>`.

### 4. Build the flashable zip
```bash
./build-zip.sh      # -> lawnchair-recents-tb311fu.zip
```

### Debug checklist
```bash
adb shell cmd overlay lookup android android:string/config_recentsComponentName   # -> app.lawnchair.nightly/...
adb shell dumpsys package | grep -A1 "^  Recents:"                                 # -> app.lawnchair.nightly
adb shell dumpsys package app.lawnchair.nightly | grep -E "MANAGE_ACTIVITY_TASKS|STATUS_BAR_SERVICE"  # granted=true
adb shell dumpsys activity service com.android.systemui/.SystemUIService | grep -A1 "LauncherProxyService state"
adb logcat -b crash
```

---

## Updating Lawnchair
**Do not** install a new nightly over it directly; the signatures differ. Instead:
1. Download the new nightly → `./patch/patch-lawnchair.sh new.apk` → `./build-zip.sh`.
2. Re-flash the zip in Magisk (or copy the APK into `/data/adb/modules/lawnchair_recents/system/priv-app/LawnchairNightly/`) → reboot.
3. If the patch script reports new permissions, regenerate the allowlist (Advanced step 3) first.

uber-apk-signer reuses its bundled debug key, so patched builds stay signature-compatible with each other.

## Uninstall / rollback
- *Magisk → Modules → remove "Lawnchair Recents Provider"* → reboot. Recents goes back to ZUI and Lawnchair becomes a normal (or removed) app. Reinstall the official nightly if you want it back as a user app.
- If it ever boot-loops: hold **Volume Down** during boot (Magisk safe mode disables modules), or `adb shell magisk --remove-modules` if adb comes up.
- Un-root: flash your **stock** `init_boot_<slot>` from the Step 2 backup. **Do not relock.**

## Known limitations
- Lawnchair is a **nightly**; it can change at any time. The patch targets one smali line.
- Patched Lawnchair is signed with a debug key, so no auto-updates.
- Widevine L3 after unlock (bootloader side effect, not this module).
- Only tested on the build listed at the top.

## Repo layout
```
module/                     Magisk module (flash as zip, see build-zip.sh)
  module.prop, customize.sh, service.sh, META-INF/
  system/product/overlay/LawnchairRecentsOverlay/LawnchairRecentsOverlay.apk
  system/priv-app/LawnchairNightly/LawnchairNightly.apk     (patched Lawnchair)
  system/etc/permissions/privapp-permissions-app.lawnchair.nightly.xml
  system/etc/sysconfig/app.lawnchair.nightly-hiddenapi-package-whitelist.xml
overlay-src/                Source of the recents RRO
patch/                      patch-lawnchair.sh + FeatureFlags.smali.diff
build-zip.sh                Builds lawnchair-recents-tb311fu.zip
```

## Credits & licence

### 🙏 All credit to the QuickSwitch authors
**All credit for this work goes to the authors of [QuickSwitch](https://github.com/skittles9823/QuickSwitch): [skittles9823](https://github.com/skittles9823), [paphonb](https://github.com/paphonb) and the Lawnchair team.** Their work is the drive behind this project. QuickSwitch worked out how to make a third-party launcher the system Recents provider: the framework overlay, systemizing the launcher, and the privapp-permission allowlist. This repo only adapts their approach to Android 16 / ZUI 17.5 and adds one Lawnchair patch on top. Their tools (`aapt2`, `zipsigner`) built the overlay used here.

**Special thanks to the [DroidRooter blog](https://www.droidrooter.com/blog/quickswitch-magisk-module)** for its QuickSwitch Magisk module write-up, which helped point the way.

### Also built on
- **[Lawnchair](https://github.com/LawnchairLauncher/lawnchair)** (GPL-3.0). The patched APK here is a modified Lawnchair build. Its complete source is upstream (branch `16-dev`), and the only change is `patch/FeatureFlags.smali.diff`.
- **[QuickSwitch](https://github.com/skittles9823/QuickSwitch)**: the original method (see above).
- **[Magisk](https://github.com/topjohnwu/Magisk)**, **[mtkclient](https://github.com/bkerler/mtkclient)**, **[Apktool](https://github.com/iBotPeaches/Apktool)**, **[uber-apk-signer](https://github.com/patrickfav/uber-apk-signer)**.
- This repo: GPL-3.0 (see `LICENSE`).
