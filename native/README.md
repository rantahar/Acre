# Native extension

[Claude Opus 5.5] C++ code loaded by Godot as a GDExtension
(`acre_native.gdextension`). It holds the map data that whole-map loops run
over, where GDScript is too slow: the block grid (`BlockGrid`), with each cell's
block type, its integer states, whether a steward can stand in it, whether
its block is loose and its order (remove, or build a type, with a priority),
neighbour queries (counts per type; the highest, lowest and summed state over
neighbours of a type; and, asking the grid's `Water`, the number of
neighbours holding visible water and their water summed), the scans for blocks of a type and for loose
blocks, and the breadth-first path search, which stewards run on worker
threads; and the water (`Water`), the amount of water in each cell and its
flows by pressure, updated every tick. GDScript creates the grid with
`BlockGrid.create`; the grid creates its water with it and owns it
(`get_water`). The grid tells its water when a cell becomes or stops being a
source block. The water points back to the grid without keeping it alive, and
a water kept after its grid is freed finds no cells.

Build, from the project root (the C++ compiler and scons come from pixi):

    pixi run fetch-godot-cpp   # once: downloads godot-cpp into native/godot-cpp
    pixi run build-native      # builds native/bin/libacre_native.*.so

Then run `godot --headless --path . --import` once so Godot registers the
extension. The game does not start without the built library.

Only the Linux debug library is built so far; the release build needs its own
target.

[Claude Opus 5.5] The web build is single-threaded and needs Emscripten 6.0.12,
the version Godot 4.8's web templates were built with, installed with emsdk in
`~/.local/emsdk` (or set `EMSDK`), and the Godot 4.8 web export templates:

    pixi run build-native-web  # builds native/bin/libacre_native.web.*.wasm
    pixi run export-web        # exports the "Web" preset to build/web
    pixi run python3 -m http.server -d build/web 8060

Then open http://localhost:8060. Without threads, `WorkerThreadPool` runs each
task at once inside `add_task`, so stewards search paths on the main thread.
