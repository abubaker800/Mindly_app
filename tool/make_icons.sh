#!/bin/sh
# Turns build/icon/*.png (from tool/render_icon_test.dart) into Android
# launcher icons, using macOS `sips`. Run from the project root.
set -e
[ -s build/icon/icon_full.png ] && [ -s build/icon/icon_foreground.png ] || { echo "Run: flutter test tool/render_icon_test.dart first"; exit 1; }
RES=android/app/src/main/res
for pair in mdpi:48:108 hdpi:72:162 xhdpi:96:216 xxhdpi:144:324 xxxhdpi:192:432; do
  d=${pair%%:*}; rest=${pair#*:}; legacy=${rest%%:*}; fg=${rest#*:}
  mkdir -p "$RES/mipmap-$d"
  sips -z "$legacy" "$legacy" build/icon/icon_full.png --out "$RES/mipmap-$d/ic_launcher.png" >/dev/null
  sips -z "$fg" "$fg" build/icon/icon_foreground.png --out "$RES/mipmap-$d/ic_launcher_foreground.png" >/dev/null
done
mkdir -p "$RES/drawable-nodpi"
for m in fresh normal tired exhausted; do
  sips -z 256 256 "build/icon/brain_$m.png" --out "$RES/drawable-nodpi/brain_$m.png" >/dev/null
done
mkdir -p store
sips -z 512 512 build/icon/icon_full.png --out store/play_store_icon_512.png >/dev/null
echo "Launcher icons and brain moods written to $RES, Play Store icon to store/."
