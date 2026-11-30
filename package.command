#!/bin/bash
# Builds the downloadable copy of the app: download/My-Diary.zip
# It does not install anything and does not touch the copy in Applications.

cd "$(dirname "$0")" || exit 1

if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Apple's developer tools are not installed. Run: xcode-select --install"
  exit 1
fi

STAGE="build/package"
APP="$STAGE/My Diary.app"
rm -rf "$STAGE"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/Info.plist"

if [ -f AppIcon.png ]; then
  ICONSET="$STAGE/AppIcon.iconset"
  mkdir -p "$ICONSET"
  for s in 16 32 128 256 512; do
    d=$((s * 2))
    sips -z $s $s AppIcon.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null 2>&1
    sips -z $d $d AppIcon.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null 2>&1
  done
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns" 2>/dev/null
  rm -rf "$ICONSET"
fi

echo "Building My Diary for packaging (about two minutes)..."
if ! xcrun swiftc -O -parse-as-library \
    -target "arm64-apple-macos13.0" \
    Sources/*.swift \
    -o "$STAGE/MyDiary-arm64"; then
  echo
  echo "BUILD FAILED."
  rm -rf "$STAGE"
  exit 1
fi

# Also build for Intel Macs and join the two into one universal app. If the Intel
# build is not possible on this machine, the app is packaged for Apple silicon only.
if xcrun swiftc -O -parse-as-library \
    -target "x86_64-apple-macos13.0" \
    Sources/*.swift \
    -o "$STAGE/MyDiary-x86_64" >"$STAGE/intel.log" 2>&1 \
   && lipo -create "$STAGE/MyDiary-arm64" "$STAGE/MyDiary-x86_64" -output "$APP/Contents/MacOS/MyDiary"; then
  echo "PACKAGE KIND: universal (Apple silicon and Intel)"
else
  cp "$STAGE/MyDiary-arm64" "$APP/Contents/MacOS/MyDiary"
  echo "PACKAGE KIND: Apple silicon only (the Intel build failed):"
  tail -5 "$STAGE/intel.log" 2>/dev/null
fi
rm -f "$STAGE/MyDiary-arm64" "$STAGE/MyDiary-x86_64" "$STAGE/intel.log"
chmod +x "$APP/Contents/MacOS/MyDiary"

codesign --force --options runtime --sign - "$APP" >/dev/null 2>&1 || codesign --force --sign - "$APP" >/dev/null 2>&1

mkdir -p download
rm -f download/My-Diary.zip
ditto -c -k --norsrc --noextattr --keepParent "$APP" download/My-Diary.zip
rm -rf "$STAGE"

echo
echo "Done. Created download/My-Diary.zip"
exit 0
