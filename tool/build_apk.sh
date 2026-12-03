#!/usr/bin/env bash
# Build the release APK from a path that Flutter and Gradle can actually handle.
#
# Why this exists: Flutter hands the project path to gradlew.bat, and cmd.exe
# stops parsing at the first "(" — so building straight from
# "...\INFAME-main(1)\INFAME-main" dies instantly with
#   'H:\Downloads\INFAME-main' is not recognized as an internal or external command
# The same happens for spaces. A directory junction does not help (Dart
# canonicalizes it back to the real path). So this script maps the project to a
# spare drive letter with subst and builds through that, which works on every
# run, not just until the next reboot.
#
# Usage:
#   tool/build_apk.sh              build the release APK
#   tool/build_apk.sh --install    build, then install over the app on the phone
#   tool/build_apk.sh --pub        run "flutter pub get" first (needs Developer
#                                  Mode on Windows; it is off by default here, so
#                                  builds otherwise use --no-pub)
#   tool/build_apk.sh --dry-run    print the resolved build path and stop

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FLUTTER_BIN="${FLUTTER_BIN:-/h/dev/flutter344/bin/flutter.bat}"
ADB_BIN="${ADB_BIN:-/h/Android sdk/platform-tools/adb.exe}"
DEVICE="${DEVICE:-RFCWA18DZ1A}"

export JAVA_HOME="${JAVA_HOME:-H:\\ANDROID STUDIO\\jbr}"
export ANDROID_HOME="${ANDROID_HOME:-H:\\AndroidSdk}"
export ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-$ANDROID_HOME}"

INSTALL=0
RUN_PUB=0
DRY=0
for arg in "$@"; do
  case "$arg" in
    --install) INSTALL=1 ;;
    --pub) RUN_PUB=1 ;;
    --dry-run) DRY=1 ;;
    -h|--help) sed -n '2,22p' "$0"; exit 0 ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

BUILD_DIR="$PROJECT_DIR"
case "$PROJECT_DIR" in
  *" "* | *"("* | *")"*)
    WIN_PATH="$(cygpath -w "$PROJECT_DIR")"

    # Reuse a mapping that already points at this project, so repeated builds
    # do not burn a fresh drive letter every time.
    DRIVE=""
    EXISTING_MAPS="$(MSYS2_ARG_CONV_EXCL='*' cmd.exe /c subst 2>/dev/null | tr -d '\r' || true)"
    while IFS= read -r line; do
      case "$line" in
        *"${WIN_PATH}") DRIVE="${line%%:*}" ;;
      esac
    done <<< "$EXISTING_MAPS"

    if [ -z "$DRIVE" ]; then
      for LETTER in Y X W V U T; do
        if [ ! -d "/$(echo "$LETTER" | tr 'A-Z' 'a-z')" ]; then
          DRIVE="$LETTER"
          break
        fi
      done
      [ -n "$DRIVE" ] || { echo "no free drive letter available for subst" >&2; exit 1; }
      powershell.exe -NoProfile -Command \
        "subst ${DRIVE}: '${WIN_PATH}'" >/dev/null
    fi
    BUILD_DIR="/$(echo "$DRIVE" | tr 'A-Z' 'a-z')"
    echo "note: project path needs a clean alias; ${DRIVE}: -> ${WIN_PATH}"
    ;;
esac

echo "project : $PROJECT_DIR"
echo "build   : $BUILD_DIR"
echo "flutter : $FLUTTER_BIN"

if [ "$DRY" = 1 ]; then
  exit 0
fi

cd "$BUILD_DIR"

if [ "$RUN_PUB" = 1 ]; then
  "$FLUTTER_BIN" pub get
fi

# --no-pub: "flutter pub get" cannot finish on this machine until Windows
# Developer Mode is enabled (Flutter needs symlinks for plugin registration),
# and dependency resolution is already complete.
"$FLUTTER_BIN" build apk --release --no-pub

APK="$BUILD_DIR/build/app/outputs/flutter-apk/app-release.apk"
[ -f "$APK" ] || { echo "build produced no APK at $APK" >&2; exit 1; }
echo "apk     : $APK ($(du -h "$APK" | cut -f1))"

if [ "$INSTALL" = 1 ]; then
  STATE="$("$ADB_BIN" -s "$DEVICE" get-state 2>&1 | tr -d '\r')"
  if [ "$STATE" != "device" ]; then
    echo "device $DEVICE is not ready: $STATE" >&2
    exit 1
  fi
  "$ADB_BIN" -s "$DEVICE" install -r "$APK"
fi
