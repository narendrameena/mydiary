#!/bin/bash
# Builds "My Diary.app" and puts it in your Applications folder.
# Double-click this file in Finder, or run:  bash build.command

cd "$(dirname "$0")" || exit 1

pause() {
  echo
  read -n 1 -s -r -p "Press any key to close this window."
  echo
}

if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Apple's developer tools are not installed yet."
  echo "A window will open to install them (free, from Apple)."
  echo "When it finishes, run build.command again."
  xcode-select --install 2>/dev/null
  pause
  exit 1
fi

APP="build/My Diary.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/Info.plist"

# App icon (optional; the app still works if this step fails)
if [ -f AppIcon.png ]; then
  ICONSET="build/AppIcon.iconset"
  rm -rf "$ICONSET"
  mkdir -p "$ICONSET"
  for s in 16 32 128 256 512; do
    d=$((s * 2))
    sips -z $s $s AppIcon.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null 2>&1
    sips -z $d $d AppIcon.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null 2>&1
  done
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns" 2>/dev/null
fi

echo "Building My Diary (this takes about a minute)..."
if ! xcrun swiftc -O -parse-as-library \
    -target "$(uname -m)-apple-macos13.0" \
    Sources/*.swift \
    -o "$APP/Contents/MacOS/MyDiary"; then
  echo
  echo "BUILD FAILED. Copy the messages above and send them to Claude."
  pause
  exit 1
fi

# Hardened runtime: other programs cannot inject code into the app or attach a
# debugger to it to get at the diary key.
codesign --force --options runtime --sign - "$APP" >/dev/null 2>&1 || codesign --force --sign - "$APP" >/dev/null 2>&1

DEST="/Applications"
if [ ! -w "$DEST" ]; then
  DEST="$HOME/Applications"
  mkdir -p "$DEST"
fi
rm -rf "$DEST/My Diary.app"
cp -R "$APP" "$DEST/"
# Remove the build copy, otherwise macOS shows two "My Diary" apps.
rm -rf "$APP" "build/AppIcon.iconset"

echo
echo "Done. My Diary is installed in $DEST"
open "$DEST/My Diary.app"
# Finished: nothing keeps running, so this window can simply be closed.
exit 0
