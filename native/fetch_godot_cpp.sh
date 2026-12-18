#!/usr/bin/env bash
# Downloads godot-cpp, the C++ bindings for GDExtension, into native/godot-cpp.
# An extension built against an older Godot API keeps working in newer Godot,
# so the latest godot-cpp release works with our Godot 4.8.
set -euo pipefail
REF=godot-4.5-stable
cd "$(dirname "$0")"
rm -rf godot-cpp
mkdir godot-cpp
curl -sSL "https://github.com/godotengine/godot-cpp/archive/refs/tags/$REF.tar.gz" \
	| tar -xz --strip-components=1 -C godot-cpp
echo "godot-cpp $REF in native/godot-cpp"
