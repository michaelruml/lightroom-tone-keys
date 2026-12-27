#!/bin/zsh
set -e
cd "${0:A:h}"
bundle="ToneKeys.lrplugin/Tone Keys.app"
mkdir -p "$bundle/Contents/MacOS"
cp app/Info.plist "$bundle/Contents/Info.plist"
swiftc -O -target "$(uname -m)-apple-macosx13.0" app/*.swift -o "$bundle/Contents/MacOS/ToneKeys"
codesign --force --sign - "$bundle"
