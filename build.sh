#!/bin/sh
# Builds Systole.app here. Needs blood and Apple's command line tools.
# Without --release it is Systole Dev, with a Spotify sign-in, settings and files of its own, so trying things can't harm the app you use.
set -eu
cd "$(dirname "$0")"
case "${1-}" in
    --release) id=local.systole name=Systole ;;
    "") id=local.systole.dev name="Systole Dev" ;;
    *) echo "usage: ./build.sh [--release]" >&2; exit 2 ;;
esac
app=Systole.app/Contents
rm -rf Systole.app Systole.iconset
mkdir -p $app/MacOS $app/Resources Systole.iconset
blood build systole.main -o $app/MacOS/systole
$app/MacOS/systole --icon Systole.iconset/icon_512x512.png
for n in 16 32 128 256; do sips -z $n $n Systole.iconset/icon_512x512.png --out Systole.iconset/icon_${n}x${n}.png >/dev/null; done
iconutil -c icns Systole.iconset -o $app/Resources/systole.icns
rm -rf Systole.iconset
# The licenses of what is built in go with every copy.
cp LICENSE NOTICE $app/Resources/
cat > $app/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>systole</string>
<key>CFBundleIdentifier</key><string>$id</string>
<key>CFBundleName</key><string>$name</string>
<key>CFBundleIconFile</key><string>systole</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSLocalNetworkUsageDescription</key><string>Spotify apps on your network find Systole, so you can pick it as a device.</string>
<key>NSAudioCaptureUsageDescription</key><string>Systole hears the Spotify songs it plays, for its visualizer and equalizer. Nothing is recorded or sent anywhere.</string>
<key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
</dict></plist>
P
# A real certificate keeps the app's identity across builds, so the keychain doesn't ask again each time.
cert=$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')
codesign --force --sign "${cert:--}" Systole.app
echo "Built $name ($id)"
