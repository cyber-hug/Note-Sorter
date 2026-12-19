#!/bin/sh
set -eu
cd "$(dirname "$0")"
app="../Note Sorter.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/"
cp notes.py "$app/Contents/Resources/"
xcrun swiftc -target "$(uname -m)-apple-macosx14.0" -module-cache-path "${TMPDIR:-/tmp}/LeafletCache" -parse-as-library NoteSorter.swift -o "$app/Contents/MacOS/Note Sorter"
temp=$(mktemp -d)
mkdir "$temp/NoteSorter.iconset"
xcrun swiftc -module-cache-path "${TMPDIR:-/tmp}/LeafletCache" Icon.swift -o "$temp/icon"
"$temp/icon" "$temp/NoteSorter.iconset"
python3 - "$temp/NoteSorter.iconset" "$app/Contents/Resources/NoteSorter.icns" <<'ICON'
from pathlib import Path
import sys,struct
def block(tag,data):
    return tag.encode()+struct.pack(">I",len(data)+8)+data
icons = [(16,"icp4","ic11"),(32,"icp5","ic12"),(128,"ic07","ic13"),(256,"ic08","ic14"),(512,"ic09","ic10")]
data=b""
for size,one,two in icons:
    for tag,suffix in [(one,""),(two,"@2x")]:
        data+=block(tag,(Path(sys.argv[1])/f"icon_{size}x{size}{suffix}.png").read_bytes())
Path(sys.argv[2]).write_bytes(block("icns",data))
ICON
codesign --force --sign - "$app"
