#!/usr/bin/env bash
# Downloads godot-cpp, the C++ bindings for GDExtension, into native/godot-cpp.
#
# Replaces any existing copy with release tag REF. compatibility_minimum in
# acre_native.gdextension must not be older than REF's Godot version.
set -euo pipefail
REF=godot-4.5-stable
cd "$(dirname "$0")"
rm -rf godot-cpp
mkdir godot-cpp
curl -sSL "https://github.com/godotengine/godot-cpp/archive/refs/tags/$REF.tar.gz" \
	| tar -xz --strip-components=1 -C godot-cpp
echo "godot-cpp $REF in native/godot-cpp"
