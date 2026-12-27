#!/bin/sh
# Makes the Systole.app that others can download: signed, checked by Apple and packed as Systole.zip.
# Needs a "Developer ID Application" certificate. PROFILE names the sign-in for Apple's check, made once with
# `xcrun notarytool store-credentials PROFILE`. Without it this only signs and packs a rehearsal, and nothing leaves this Mac.
set -eu
cd "$(dirname "$0")"
cert=$(security find-identity -v -p codesigning | awk '/Developer ID Application/ {print $2; exit}')
[ -n "$cert" ] || { echo "No Developer ID Application certificate in the keychain." >&2; exit 1; }
./build.sh --release
codesign --force --options runtime --timestamp --sign "$cert" Systole.app
codesign --verify --strict Systole.app
rm -f Systole.zip
ditto -c -k --keepParent Systole.app Systole.zip
if [ -z "${PROFILE-}" ]; then
    echo "Rehearsal: signed and packed, but not checked by Apple. Set PROFILE for a real one."
    exit 0
fi
xcrun notarytool submit Systole.zip --keychain-profile "$PROFILE" --wait
# Fails unless Apple accepted it.
xcrun stapler staple Systole.app
spctl --assess --type execute Systole.app
# Packed again, now with Apple's ticket inside.
rm Systole.zip
ditto -c -k --keepParent Systole.app Systole.zip
shasum -a 256 Systole.zip
