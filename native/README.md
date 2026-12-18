# Native extension

[Claude Opus 5.5] C++ code loaded by Godot as a GDExtension
(`acre_native.gdextension`). It holds the map data that whole-map loops run
over, where GDScript is too slow: the block grid (`BlockGrid`), with each cell's
block type and whether a steward can stand in it, the scan for loose blocks,
and the A* path search, which stewards run on worker threads.

Build, from the project root (the C++ compiler and scons come from pixi):

    pixi run fetch-godot-cpp   # once: downloads godot-cpp into native/godot-cpp
    pixi run build-native      # builds native/bin/libacre_native.*.so

Then run `godot --headless --path . --import` once so Godot registers the
extension. The game does not start without the built library.

Only the Linux debug library is built so far; the release and web builds need
their own targets (web needs Emscripten).
