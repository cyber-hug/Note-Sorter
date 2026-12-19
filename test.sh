#!/bin/sh
set -eu
cd "$(dirname "$0")"
python3 -B test_notes.py
temp=$(mktemp -d)
sed '/^struct Pill/,$d' NoteSorter.swift > "$temp/Model.swift"
xcrun swiftc -target "$(uname -m)-apple-macosx14.0" -module-cache-path "${TMPDIR:-/tmp}/LeafletCache" -parse-as-library "$temp/Model.swift" TestDeck.swift -o "$temp/check"
"$temp/check"
