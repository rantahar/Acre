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
- Water enters from the map boundary at specific boundary slices
- Water cannot just flow out the edge unless there is an aquifer

## Physics
[Claude Opus 5.5]

One set of rules for all blocks, water included. Momentum replaces a stored water direction.

For each block:
  - location, displayd
  - momentum, if not resisted moves that way
  - friction, sticking to other blocks
  - gravity adds downward momentum, causes water to equalize, solid block stays up due to side friction.


### Momentum and gravity
- Each block has an integer momentum vector
- Gravity adds 1 downward per tick unless the block is supported
- Friction takes 1 off per tick while the block touches something
- Momentum 0: the block is still. Still water follows the difference-of-2 rule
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

Blocky water moving as whole blocks dithers, so water is simulated as amounts per cell instead (like ONI); a blocky version that works would have been nicer but does not seem possible, with momentum per flow direction, driven by pressure. Liquids and gases need this kind of system; solids need a different one (block momentum and the stability rule above).

- Water is counted in units, 100 to a block; water amounts and flows are floating point; a cell is drawn as water when it holds at least 1 unit, and less than 0.01 units counts as dry
- 8 ticks per second; sources do not block: water appears in the source cell itself, 10 units per tick (0.8 blocks per second), stopping while the pressure at the source is 400 units (4 blocks) or more, so a closed basin fills to a fixed depth; open edges of the map drain water (until aquifer edges exist)
- Pressure is a field kept from tick to tick. A cell that is not full has pressure equal to its water; a full cell takes, once per tick, the average of what its open neighbours imply: a side neighbour's pressure, the pressure above plus 100, the pressure below minus 100, air as 0. Pressure so spreads through full water in all directions, a cell or so per tick, and in still water grows by 100 per layer of depth. It is not solved within a tick: flow evens it out over ticks
- Pressure compresses water: a cell holds 100 units up to pressure 100, growing evenly to 112.5 at pressure 200 (a full block of water above). Only water overlaps water, solids hold none. In a deep pool every cell below the top holds 112.5, so flows between full cells cannot change amounts and the pool is still
- Vertical movement has no momentum, so nothing is thrown and falling water splashes to a stop; water moves at most one cell up or down per tick. Each tick water first falls (filling the cell below to its capacity, unless pressure there pushes up), then flows sideways, then rises: what a cell holds beyond its capacity, or what pressure pushes up when it exceeds the pressure above plus a block's weight (an eighth of the excess, at most 12.5 units per tick). That pushes water up a pipe that turns up: a U-tube levels out
- Rain falls as a solid water block that becomes water when it touches a block below
- Sideways flow follows the virtual pipe model (Mei et al. 2007) layer by layer, driven by the pressure difference between side neighbours on the same layer
- Every cell keeps a flow (momentum) toward each of its four side neighbours, in units per tick. Each tick friction takes 5% of each flow, then an eighth of the pressure difference is added; a flow is at most 12.5 units per tick (PUSH_SHARE times a full block; momentum cap) and flows below 0.01 units do not move water; flows are scaled down to what the cell holds if they add up to more, and to the room of the cell they flow into (its capacity less what it holds, plus what it sends out); the flows then move that many units
- History: vertical momentum made a deep column compress and bounce. Pressure as the water in the unbroken run above a cell could not pass through a tunnel or up a pipe, so a U-tube never levelled, and a fixed 110-unit cell limit let full cells at the bottom of a pool keep pushing water into each other. Dividing the push by the column depth (an earlier 2D-like fix) was dropped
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
- [Claude Opus 5.5] The grid is C++ (native/, a GDExtension): each cell holds its block type (0 empty) and whether a steward can stand there, recomputed from the neighbours after every change. Whole-map loops (target scans, path search: outward from the steward to the first target found) live there; GDScript calls cost ~0.5 µs, C++ ~0.02 µs. A search over the whole map takes ~0.3 ms. Stewards think (search) on worker threads; the grid has a read/write lock for that
- [Claude Opus 5.5] Grid and drawn blocks must agree. A picked-up block leaves the grid (the cell is empty; the steward and carried block are not recorded) and is recorded again when placed. Moving blocks (not built yet) reserve both cells until done; a moving block cannot be picked up; on arrival the block is recorded and the reservation released. tests/check_grid_consistency.gd checks the drawing against the grid and that blocks are only moved

## Needs chain (example)
- House → table → bed → steward is content
- House: walls on 4 sides, ≥8 blocks per side, plus a roof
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
- Exact water rule: what "down 2 blocks" means in the grid
- Collision rule: what happens when two blocks move into the same cell, and the fixed update order
- Stability limit: distance from support (local, cheap, caps overhang length) or weight carried (needs load propagation, heavy roofs fail realistically)
- Receptor drain: without limit (works like a plughole) or at a fixed rate (water backs up in wet periods, so flooding comes from the rules)
- Engine: web app (as in the RTS test) or Godot
- Block colours: a fixed palette, one per block type, or procedural colours created by interactions
