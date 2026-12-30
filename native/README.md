# Native extension

[Claude Opus 5.5] C++ code loaded by Godot as a GDExtension
(`acre_native.gdextension`). It holds the map data that whole-map loops run
over, where GDScript is too slow: the block grid (`BlockGrid`), with each cell's
block type, its integer states, whether a steward can stand in it, whether
its block is loose and its order (remove, or build a type, with a priority),
neighbour queries (counts per type; the highest, lowest and summed state over
neighbours of a type; and, asking the grid's `Water`, the number of
neighbours holding visible water and their water summed), the scans for blocks of a type and for loose
blocks, and the cheapest-path search, which stewards run on worker
threads; and the water (`Water`), the amount of water in each cell and its
flows by pressure, updated every tick. GDScript creates the grid with
`BlockGrid.create`; the grid creates its water with it and owns it
(`get_water`). The grid tells its water when a cell becomes or stops being a
source block. The water points back to the grid without keeping it alive, and
a water kept after its grid is freed finds no cells.

## API

`BlockGrid`, made with `BlockGrid.create`:
- Blocks: `get_block`, `set_block`, `fill_box`, `find_blocks`, `contains`, `size`.
- States of a cell, meaning set by its block type: `get_state`, `set_state`.
- Neighbours: `count_neighbours`, `max_`, `min_` and `sum_neighbour_state`,
  `count_water_neighbours`, `sum_neighbour_water`. These and `get_state` also
  have an `_each` form for many cells.
- Loose blocks: `is_loose`, `set_loose`, `find_loose_blocks`.
- Orders: `set_order`, `get_order`, `get_order_type`, `get_order_priority`,
  `find_orders`.
- Walking: `clearance`, `can_stand`, `is_in_reach`, `find_path`.
- `get_water`: the grid's `Water`.

`Water`:
- `tick`: one step of flow.
- `get_amount`, `is_wet`, `is_visible`, `holds_water`, `get_pressure`, `get_flow`.
- `add`, `take`, `displace_up`.
- `wet_cells`, `visible_cells`.

The headers in `src/` describe each one. It uses nothing outside this folder but
the block type numbers for water sources.

## Building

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
