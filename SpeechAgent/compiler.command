#!/bin/sh
set -eu
cd "$(dirname "$0")"
source_dir="$PWD"
# Le dossier Documents est gere par un File Provider : ses attributs Finder
# empechent codesign. Le bundle genere reste dans un cache local stable.
cache="/private/tmp/TP_IHM_SpeechAgent-$(id -u)"
app="$cache/SpeechAgent.app"
exe="$app/Contents/MacOS/SpeechAgent"
if [ -x "$exe" ] && [ "$exe" -nt SpeechAgent.swift ] && [ "$exe" -nt Grammar.swift ] && [ "$exe" -nt Info.plist ] && codesign --verify "$app" 2>/dev/null; then
  echo "$app"; exit 0
fi
mkdir -p "$cache/module-cache"
staging="$(mktemp -d /private/tmp/ihm-speech-build.XXXXXX)"
trap 'rm -rf "$staging"' EXIT
mkdir -p "$staging/SpeechAgent.app/Contents/MacOS"
cp -X Info.plist "$staging/SpeechAgent.app/Contents/Info.plist"
xcrun swiftc -swift-version 5 -module-cache-path "$cache/module-cache" -emit-executable \
  "$source_dir/Grammar.swift" "$source_dir/SpeechAgent.swift" -o "$staging/SpeechAgent.app/Contents/MacOS/SpeechAgent"
xattr -cr "$staging/SpeechAgent.app"
codesign --force --sign - "$staging/SpeechAgent.app" >&2
if [ -d "$app" ]; then mv "$app" "$staging/old.app"; fi
mv "$staging/SpeechAgent.app" "$app"
echo "$app"
