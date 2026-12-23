# Acres game — design and build order

Simulation set in the Acres (world: `claude/solarpunk-world.md`). Design notes live here; development happens in Claude Code, not in this project.

## Core idea
- Simple objects, simple rules; complexity comes from interactions between objects
- No conflict (not an RTS). Managing a plot/garden; can grow into a city
- Must scale: something simple should never take ages to build
- Can just let it run; stewards act on their own

## World and grid
- Placed blocks: always on the grid, always the same size
- Moving objects (characters, carried items) can be smaller blocks, off-grid
- Visuals: Lego-like, rounded edges, simple cartoony palette
- Map is bigger than the player's plot; neighbours' plots surround it

## Block rules (first set)
- Brown (soil) + water → green (plant)
- [Claude Opus 5.5] Current rules (native/src/block_rules.h, run every tick before the water; tests/check_block_rules.gd):
  - A block touches water when a face neighbour holds visible water (at least 1 unit)
  - Brown touching water takes 10 units from that water cell and turns green
  - Green not touching water for 1 minute (480 ticks) turns brown. The generated map's green dries out too, except along water
  - An empty cell in the middle of a ring of 8 white blocks on its layer gets a white block after 5 seconds (40 ticks); water in it is lost
- [Claude Opus 5.5] Planned structure: one GDScript class per block type in blocks/, holding that type's rules readably. Every cell will have rules, so a per-cell GDScript update may be too slow; one option is that each class's update runs over all blocks of its type in C++. Block updates only need to run about once per second, not every water tick
- [Claude Opus 5.5] These are too simple for the long run. The game lives on many interesting combinations, and on many recipe-like rules for things that can be built. Patterns of dirt types grow different trees. A forest floor (if the map starts as a forest) grows trees, but only a couple of kinds; interesting trees need cultivation
- Water enters from the map boundary at specific boundary slices
- Water cannot just flow out the edge unless there is an aquifer

## Physics
[Claude Opus 5.5]

One set of rules for all solid blocks (planned). Water uses amounts per cell instead (below).

For each block:
  - location, displayd
  - momentum, if not resisted moves that way
  - friction, sticking to other blocks
  - gravity adds downward momentum, causes water to equalize, solid block stays up due to side friction.


### Momentum and gravity
- Each block has an integer momentum vector
- Gravity adds 1 downward per tick unless the block is supported
- Friction takes 1 off per tick while the block touches something
- Momentum 0: the block is still
- Speed is capped at 1 cell per tick, so blocks cannot skip through each other
- Pushing passes momentum along a row of blocks
- Two blocks moving into the same cell need a collision rule. Update order is fixed so results are repeatable

### Stability (support)
- Momentum does not hold buildings up: it only decides how something falls once the support rule says it does
- Side friction is what holds a roof up. Shortcut: solid blocks are fixed to their neighbours up to a load limit
- Cheap version: each block has an integer stability
  - Ground blocks: maximum value
  - Resting on a block: the same value as the block below
  - Held only from the side: the neighbour's value minus 1
  - 0: the block falls, and momentum takes over
- Updates locally; cutting a pillar collapses everything it held up
- The limit depends on material (stone spans further than soil), which makes choosing materials matter
- Can be upgraded to weight-based load later if a span limit alone feels wrong

### Water as amounts (current implementation)
[Claude Opus 5.5]

Blocky water moving as whole blocks dithers, so water is simulated as amounts per cell instead (like ONI); a blocky version that works would have been nicer but does not seem possible. Water has momentum per flow direction, driven by pressure. Liquids and gases need this kind of system; solids need a different one (block momentum and the stability rule above).

- Water is counted in units, 100 to a block; amounts are floating point; a cell is drawn as water when it holds at least 1 unit, and less than 0.01 units counts as dry. Only water overlaps water, solids hold none
- Water is slightly compressible, and pressure follows from the amount in the cell alone: p = amount up to a full block, plus 10 for every unit beyond it (COMPRESSION_PRESSURE). A full block of water above presses 10 extra units into a cell, so a settled pool holds 10 more units per layer of depth and its pressure grows by 100 per layer. Air has pressure 0. The weight in the flow equation stays a fixed 100 per block (Boussinesq approximation): with the real amount, the soft compression would make deep water exponentially heavier
- Every cell keeps a flow (momentum) toward each of its six neighbours, in units per tick: f = 0.95 f + 0.25 (p - p_n - 100 dz) / (k + k_n), where dz is +1 toward the cell above and -1 toward the cell below, and k is the pressure one more unit adds to a cell (1 up to a full block, 10 beyond it). The last factor is the amount that would even out the two pressures, so compressed water moves as calmly as surface water; dividing by the pressure difference alone made compressed cells flip every tick. Read in amounts: gravity is worth 100 units at the free surface and 10 inside the water, so the kink in the pressure function is where the block stops taking water freely
- Flows are at most 12.5 units per tick and flows below 0.01 units do not move water; flows are scaled down to what the cell holds; all flows then move at once. Water flowing off the side or top of the map is lost (open edges drain until aquifer edges exist)
- Falling is the downward flow: no free-fall step. Water pours down as a stream, its front moving at most one cell per tick. Bouncing is physical; friction (5% of each flow per tick) turns it into heat so that drops bounce and pools settle
- 8 ticks per second; sources do not block: water appears in the source cell itself, 10 units per tick (0.8 blocks per second), while the pressure there is below 330. Water flowing away keeps the source's pressure low while filling, so the source overshoots a little and never takes the excess back; 330 fills a closed 5 x 5 pool 4 blocks deep (bottom pressure 400). The coarse step is on purpose; the overshoot depends a little on the basin
- Rain falls as a solid water block that becomes water when it touches a block below
- [Claude Opus 5.5] Placing a block (BlockType.place, used by stewards and the white ring) moves the water in the cell and the water column above it up by one cell (Water.displace_up). Under a block the top water cell keeps the extra, compressed; water with no room above (a block right above, or the top of the map) is lost
- Water is C++ (native/src/water.h), like the grid: one tick on the river map takes about 0.05 ms (1.9 ms in GDScript). tests/check_water.gd checks settling, falling, a U-tube, a filling pool, a channel and the generated river
- History: a stored water direction, then whole blocks (dithered); vertical momentum without damping bounced; pressure as the water above a cell could not pass a tunnel, so a U-tube never levelled; a pressure field averaged from neighbours was not tied to the amounts, so compression depended on how water arrived; pressure differences times a fixed share were unstable in compressed water
- Weight on a floor held up from the side has a direction, so this pressure model does not cover building stability

### Water sources and sinks
- Sources: inflow slices on the map edge
- Sinks: receptor blocks on the edge (aquifers). The rest of the edge holds water in
- With defined sources and sinks, water is conserved everywhere inside the map

## Stewards and player
- Steward: two blocks (large body, small head), floating, leaning toward movement or object of interest
- Stewards act on their own (water plants automatically, build toward needs)
- Player is an abstraction with agency: can guide any steward, not only the original one
- One steward by default; build housing to bring in more
- Reaching higher layers needs a way up (stairs, scaffolding)
- [Claude Opus 5.5] First steward job, before dynamic blocks: pick up a dirt block and place it on stone; pick up water (takes 100 units from a water cell) and place it on the dirt, which grows a green block on top
- [Claude Opus 5.5] Model (placeholder): a bit narrower than a block so it floats on top of one, a bit taller than a block with the head; head narrower than the body (stewards/steward_model.gd)
- [Claude Opus 5.5] Carries 10 water units at most, from any cell with visible water; carried things show as a 0.6 block in front
- [Claude Opus 5.5] Paths: A* on the live grid (no prebuilt graph), since the map changes and many stewards will change it
- [Claude Opus 5.5] The grid is C++ (native/, a GDExtension): each cell holds its block type (0 empty) and whether a steward can stand there, recomputed from the neighbours after every change. Whole-map loops (target scans, path search: outward from the steward to the first target found) live there; GDScript calls cost ~0.5 µs, C++ ~0.02 µs. A search over the whole map takes ~0.3 ms. Stewards think (search) on worker threads; the grid has a read/write lock for that. On the web build (no threads) the search runs on the main thread inside WorkerThreadPool.add_task
- [Claude Opus 5.5] Grid and drawn blocks must agree. A picked-up block leaves the grid (the cell is empty; the steward and carried block are not recorded) and is recorded again when placed. Moving blocks (not built yet) reserve both cells until done; a moving block cannot be picked up; on arrival the block is recorded and the reservation released. tests/check_grid_consistency.gd checks the drawing against the grid and that blocks are only moved

## Engine and builds
[Claude Opus 5.5]

- Godot 4.8 with the GL Compatibility renderer; map-wide loops (grid, path search, water) are C++ in a GDExtension (native/)
- Web export: official 4.8 templates, extension built with Emscripten 6.0.12 without threads (`pixi run build-native-web`, `pixi run export-web`); the game runs well in the browser (tested 2026-12-20). The browser needs WebGL 2 (Godot 4 has no WebGL 1 fallback)
- Only debug builds so far; no release build task

## Player orders
[Claude Opus 5.5]

Planned, not implemented: the player marks cells, stewards do the work.
- Mark a block placement: the steward places a white block (basic concrete)
- [Claude Opus 5.5] White supply: the generated map has a 3 x 3 white area in the middle of one side of the plot, off the river (TerrainGenerator.supply_centre). The ring rule refills its middle within 5 seconds, so white blocks are free for now. It will later become the store; a UBI means something is generated anyway
- Mark blocks for removal: the steward takes them away
- Mark storage space: where stewards keep blocks (removed blocks go there)

## Making blocks
[Claude Opus 5.5]

Planned: a way to make new block types, for example an automation block, a tea block and a water holding block. How they are made is open (see Recipes: workbench conversion).

## Needs chain (example)
- House → table → bed → steward is content
- [Claude Opus 5.5] House: an area of at least 4 x 4 blocks with a wall on 4 sides, each side at least 12 filled blocks, and a full ceiling. A steward can live in a house and lives in the best one; a house with a table and a bed is good
- Table: 4 blocks supported by 2, green plant block on top

## Recipes
- A recipe = a set of blocks you select and place with one command (so you don't build a house by hand)
- Recipes do not determine interactions; block rules do
- Templates exist but are also discovered
- Workbench + AI assistant convert blocks into other kinds

## Neighbours
- Neighbours react to what you do on your plot: may like it or hate it
- Watching neighbours is one way to discover interactions

## Goals
- First iteration: no goal beyond discovery
- Score (not a timer, not required): the plot's value at auction when the steward grows old
- Later: ONI-like environmental hazards

## Build order
1. **Block sandbox** — grid, ~4 block types, water flow and growth rules, boundary inflow. No stewards, no recipes. Player places blocks directly.
   - Checkpoint: does placing water and soil produce surprises within ~30 min of play? If not, rework the rules before going further.
   - Before writing collision code: build a roof and a bridge under gravity. The support rule to use is the one that keeps them standing while a cut pillar still collapses.
2. **River demo** — map with a river; one steward picks up water and puts it on brown → green. Steward with its two-block body and leaning.
3. **Player as abstraction** — select and guide any steward; steward autonomy via the needs chain.
4. **Shapes and recipes** — building recognition by shape (house, table, bed); recipes as one-command placement; workbench conversion.
5. **Bigger map and neighbours** — plot inside a larger map, edge/aquifer rules, neighbour reactions.
6. **Scaling and score** — housing and more stewards; auction-value score; then hazards.

## Open questions
- [Claude Opus 5.5] House ranking: what besides a table and a bed makes one house better than another
- Collision rule: what happens when two blocks move into the same cell, and the fixed update order
- Stability limit: distance from support (local, cheap, caps overhang length) or weight carried (needs load propagation, heavy roofs fail realistically)
- Receptor drain: without limit (works like a plughole) or at a fixed rate (water backs up in wet periods, so flooding comes from the rules)
- Block colours: a fixed palette, one per block type, or procedural colours created by interactions
