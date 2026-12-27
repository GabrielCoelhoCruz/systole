#!/bin/sh
# Makes the Systole.app that others can download: signed, checked by Apple and packed as Systole.zip.
# Needs the "Developer ID Application" certificate of TEAM. PROFILE names the sign-in for Apple's check, made once with
# `xcrun notarytool store-credentials PROFILE`. Without it this makes Systole-rehearsal.zip, which isn't for others:
# the app in it is signed, and Apple saw nothing of it but the request for a timestamp.
# Systole.zip is there only when everything passed.
set -eu
cd "$(dirname "$0")"
rm -f Systole.zip Systole-rehearsal.zip
team=${TEAM-4RM24AFBSG}
cert=$(security find-identity -v -p codesigning | awk -v team="($team)" '/Developer ID Application/ && index($0, team) {print $2; exit}')
[ -n "$cert" ] || { echo "No Developer ID Application certificate of $team in the keychain." >&2; exit 1; }
./build.sh --release
codesign --force --options runtime --timestamp --sign "$cert" Systole.app
codesign --verify --strict Systole.app
ditto -c -k --keepParent Systole.app Systole-rehearsal.zip
if [ -z "${PROFILE-}" ]; then
    echo "Rehearsal: signed and packed, but not checked by Apple. Set PROFILE for a real one."
    exit 0
fi
xcrun notarytool submit Systole-rehearsal.zip --keychain-profile "$PROFILE" --wait
# Fails unless Apple accepted it.
xcrun stapler staple Systole.app
spctl --assess --type execute Systole.app
# Packed again, now with Apple's ticket inside.
ditto -c -k --keepParent Systole.app Systole-rehearsal.zip
mv Systole-rehearsal.zip Systole.zip
shasum -a 256 Systole.zip
