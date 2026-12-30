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
- [Claude Opus 5.5] Block types are GDScript classes, one per type in world/blocks/types/ (a Block subclass with name, colour and rules); BlockType lists them. BlockRules (world/blocks/block_rules.gd) runs a block tick once per second: it finds the blocks of each type with rules (BlockGrid.find_blocks, C++), then each type updates all its blocks. Soil keeps its groundwater level in its grid state. If the rules grow too slow, a type's update over all its blocks can move to C++. tests/check_block_rules.gd
- [Claude Opus 5.5] Current rules, only green and brown have any. Both are soil blocks (world/blocks/soil_block.gd) holding a groundwater level in grid state 0: the groundwater elevation from the river, falling by 1 per block of distance and spreading at most one block per block tick (a distance field, chosen because it gives the wanted band by definition and runs fast):
  - Each block tick a soil block's level becomes the highest of: its own - 1; its highest green side neighbour's - 1 and its green neighbour below's - 1 (moving sideways or up loses 1); its green neighbour above's (moving down loses nothing); and 9 if a face neighbour holds visible water. Brown with a level above 0 turns green; green at 0 or below turns brown. The neighbour levels come from BlockGrid.max_neighbour_state_each (C++) over the side, above and below neighbourhoods
  - So on flat ground green reaches 9 blocks from water (9, 8, ... 1), the dirt below green is green at the same level, and a block away from water dries in 9 seconds
  - Soil does not use up the water it touches (a drain of 1 unit per touching water cell per tick kept the river from reaching the map edge)
  - Watering: a steward binds 1 unit of water into a water bundle block (world/blocks/types/water_bundle.gd) and puts it on the soil. At the next block tick it soaks in all at once and the soil is watered for 60 block ticks (grid state 1); a watered block has groundwater level at least 2, so it is green, its side neighbours get 1 and nothing further. Off soil, a bundle becomes 1 unit of water. Watering does not spread; the level it grants does, by the groundwater rule
  - Bushes: a green block with a dry empty cell above, at least 3 of its 26 neighbours holding visible water, at least 9 green neighbours and no leaf neighbour grows a bush above it (a leaf block with spread 0). About 35 grow along the river on a generated map
  - Trees grow from patterns of blocks; the first is a plus sign: a green block with green on all four sides, at groundwater level exactly 2 with no green neighbour higher (a watered spot, never the river band), plants a small tree above it. A single watered block, such as the steward's raised patch, just stays green; that is intended, it will be a houseplant inside (perhaps later its own kind, labelled a bush, but it must stay waterable, so it is a green block for now). A small tree (WoodBlock.plant) starts as a wood block (world/blocks/types/wood.gd) with 3 more blocks to grow and no branches, so the trunk is 4 blocks tall with a leaf of spread 3 on top. A taller tree will need deeper soil. Each block tick every wood block grows the next one into the empty cell in its direction, with 1 less to grow. A branching tree (WoodBlock.plant_branching, nothing plants one yet) has 5 more blocks to grow, so its trunk is 6 blocks tall, and a random 1 to 3 blocks until it branches. At the branch point 1 to 4 branches grow toward random different sides, each as long as the trunk above that point less 1. A branch climbs at 45 degrees: its first block is beside the trunk, then it steps up and sideways in turn (always through a face). Straight sideways branches looked too long; the voxel editor's tree.py (voxeleditor.entities.tree) tilts branches 25-45 degrees from their parent plus an upward bias, and splits recursively. The trunk top grows a leaf with spread 3, a branch end a leaf with spread 1; a leaf with spread d puts leaves with spread d - 1 into its empty face neighbours. Random choices are seeded from the tree's cell. Trees and bushes stay when the ground dries (for now).
  - The generated map has no green; green grows from the water. A placed green holds nothing (a carried block keeps only its type)
  - One block update takes 10-20 ms on a 64 x 64 x 16 map with ~1 800 green blocks; on seed 11 with ~2 500 green blocks the slowest is 10 ms at 16 levels and 13 ms at 80 (a water tick 0.07 ms)
- [Claude Opus 5.5] Map height: the game map is 64 x 64 x 80 (World.MAP_SIZE). The land uses the lowest ~16 levels; the rest is room for trees and buildings (a skyscraper of 10 floors of 6 blocks needs ~60 levels above the land). The terrain generator caps rock at the map height less the dirt and 2, so on a taller map the highest peaks are no longer clipped
- [Claude Opus 5.5] Real soil physics, for later rules: soil water moves by capillary suction and gravity (Richards equation), a strongly nonlinear diffusion: wet soil conducts hundreds to millions of times better than dry, so water moves as a sharp wetting front. Capillary spreading alone reaches decimetres to about a metre before evaporation and plants (a few mm a day) dry it. Wide green bands along rivers come from groundwater: the river feeds a water table sloping away from it, and plants are green where their roots reach it, so green follows height above the water table more than distance from the river. Options: a water table per column, spreading from water and set by terrain (green valleys, dry ridges, digging and dams change what grows); nonlinear diffusion with fine units (a sharp, conserved band edge); proportional evaporation with fine units (exponential fall-off, width about sqrt(D / k))
- [Claude Opus 5.5] Planned: ground being green needs a more complicated rule than neighbours only. Containers that hold a liquid, and pipes (for example bamboo). Today all blocks are solid and all liquid is water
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
- [Claude Opus 5.5] Water is a separate layer that exists in the grid: BlockGrid.create creates the grid's Water, the grid owns it, and the grid tells it when a cell becomes or stops being a source block, so sources placed later work too. GDScript gets it with grid.get_water()
- 8 ticks per second; sources do not block: water appears in the source cell itself, 10 units per tick (0.8 blocks per second), while the pressure there is below 330. Water flowing away keeps the source's pressure low while filling, so the source overshoots a little and never takes the excess back; 330 fills a closed 5 x 5 pool 4 blocks deep (bottom pressure 400). The coarse step is on purpose; the overshoot depends a little on the basin
- Rain falls as a solid water block that becomes water when it touches a block below
- [Claude Opus 5.5] Placing a block (BlockType.place, used by stewards) moves the water in the cell and the water column above it up by one cell (Water.displace_up). Under a block the top water cell keeps the extra, compressed; water with no room above (a block right above, or the top of the map) is lost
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
- [Claude Opus 5.5] First steward job, now automatic orders (stewards/patch_orders.gd, priority -1): build a stone on the ground in the map centre, then a dirt block on it, with the nearest ground dirt block ordered removed to build it from, then a water bundle on the dirt whenever it is dry. On seed 11 a round trip for water takes ~15-30 s, so the patch is brown for part of each cycle
- [Claude Opus 5.5] Reach: a steward reaches a side cell from two levels below its own cell to two above (BlockGrid.find_path, find_loose_blocks), so it can put the water bundle on the patch (2 above the ground) from flat ground. Later, perhaps: keep the reach at 1 up and, when a target is out of reach, fetch a stone and put it next to the target as a step
- [Claude Opus 5.5] Model (placeholder): a bit narrower than a block so it floats on top of one, a bit taller than a block with the head; head narrower than the body (stewards/steward_model.gd)
- [Claude Opus 5.6] Carries up to 5 blocks (Steward.MAX_BLOCKS), or 1 water unit (one water bundle) from any cell with visible water; it shows one 0.6 block in front, of the most common type carried
- [Claude Opus 5.5] Paths: A* on the live grid (no prebuilt graph), since the map changes and many stewards will change it
- [Claude Opus 5.6] Climbing: a step up costs 1.67 level steps in the path search (BlockGrid.STEP_COST 3, CLIMB_COST 5) and takes 1.67 times as long to walk. A step down costs the same as a level step in the search, but takes 1.56 times as long because the slanted way is longer
- [Claude Opus 5.5] The grid is C++ (native/, a GDExtension): each cell holds its block type (0 empty) and whether a steward can stand there, recomputed from the neighbours after every change. Whole-map loops (target scans, path search: outward from the steward to the first target found) live there; GDScript calls cost ~0.5 µs, C++ ~0.02 µs. A search over the whole map takes ~0.3 ms. Stewards think (search) on worker threads; the grid has a read/write lock for that. On the web build (no threads) the search runs on the main thread inside WorkerThreadPool.add_task
- [Claude Opus 5.5] Grid and drawn blocks must agree. A picked-up block leaves the grid (the cell is empty; the steward and carried block are not recorded) and is recorded again when placed. Moving blocks (not built yet) reserve both cells until done; a moving block cannot be picked up; on arrival the block is recorded and the reservation released. tests/check_grid_consistency.gd checks the drawing against the grid and that blocks are only moved

## Architecture: data, rules and display apart
[Claude Opus 5.5]

The game keeps its state as data, its dynamics as rules over that data, and drawing as a view of it, instead of the usual Godot way of one node per object with its own display.
- Data: one grid, stored as per-cell arrays, separate per kind of data where that is simpler or faster (no single array of structures). BlockGrid holds each cell's block type (0 empty), its integer states (BlockGrid.CELL_STATES of them, now 2; their meaning depends on the block type, and all are 0 when the type changes) and whether a steward can stand there; Water holds each cell's water and flows in its own arrays. All data about a block lives on the grid; there is no object per block
- Neighbour queries are the basic building blocks of rules. The grid answers them in C++, and each block type's rule calls the ones it needs from GDScript, for one cell or for many (the *_each form): counts of neighbours per type (count_neighbours); the highest, lowest and summed state over neighbours of a type (max_, min_, sum_neighbour_state); and, asking the grid's Water (BlockGrid.get_water; the grid creates its water with itself and owns it), the neighbours holding visible water and the water summed over them (count_water_neighbours, sum_neighbour_water). Neighbourhoods: the 6 faces, the 8 on the cell's layer, all 26, the 4 sides, the cell above, the cell below. Values needed only within one sweep stay local to it. [Claude Opus 5.5] The soil rules count water neighbours this way (faces for touching water, all 26 for bushes)
- Rules: Water.tick moves water; each block type's class (world/blocks/types/) updates all blocks of its type in a block tick. There is one Block object per type, not per block: it describes the type and holds its rules. Block types keep no data about blocks
- Display: BlockRenderer and WaterRenderer draw the data; nothing in the data or rules calls them. MapRenderer follows the signals of World, so the simulation also runs without drawing (as in the tests)
- Why: a map of tens of thousands of blocks would be as many nodes, rules would have to work across nodes, and the C++ scans (paths, water, finding blocks) need plain arrays

## Code structure
[Claude Opus 5.6]

Each folder's README.md is its API: a minimal list of what other folders may call. Everything else in the folder is internal. A file's API is its functions, signals and variables without a leading underscore; only its own file uses the others (subclasses and tests may too)
- Nodes match the modules that run: Main has a World, a Stewards, a MapRenderer and a UI node, besides the sun and the sky, and main.gd only connects them. Stewards has one child node per steward, added in code. Blocks, terrain and plans are data and rules, not nodes
- Changes are announced by World only: stewards and the UI change the grid, and main.gd passes their signals on to World's, which MapRenderer follows
- native/: C++ grid and water, the state of the world and of the plan (orders), with fast queries
- world/: what exists and happens on the map. GDScript first; the proven slow parts later move into native/
  - world/blocks/: block types and their rules, active objects that run their own dynamics
  - world/terrain/: map generation
  - world/plans/: orders and recipes, sets of orders that both the UI and the stewards give. Not really a property of the world, but close to it
  - world/cell_space.gd: converts between cells and positions in the scene, for drawing, picking and stewards
  - Not built: comfort and pattern matching. They are part of the dynamics, so they go here, and probably into native/ later. Patterns should come from simple dynamics where possible; tables, beds and houses may need matching
- stewards/: stewards, how they carry out orders, and their automatic orders
- ui/: mouse and keyboard to plans: the buttons (order_tools.gd), dragging and its shapes (drag_tool.gd, order_drag.gd, shapes.gd), placing recipes (recipe_tool.gd), icons, camera
- map_renderer/: draws what is on the grid: blocks, water and orders. Things that are nodes, such as stewards, draw themselves
- block_generator/: script that makes the block meshes; not used by the game
- Other modules call the native grid directly for simple questions about cells. Only language they share that is more than that goes into world/
- A steward should place few things: a small house with stairs, a plant (dirt, for now) on a table in the house, and a bed in the house; and water dirt that was placed on purpose

## Engine and builds
[Claude Opus 5.5]

- Godot 4.8 with the GL Compatibility renderer; map-wide loops (grid, path search, water) are C++ in a GDExtension (native/)
- Web export: official 4.8 templates, extension built with Emscripten 6.0.12 without threads (`pixi run build-native-web`, `pixi run export-web`); the game runs well in the browser (tested 2026-12-20). The browser needs WebGL 2 (Godot 4 has no WebGL 1 fallback)
- Only debug builds so far; no release build task

## Player orders
[Claude Opus 5.5]

The player marks cells, stewards do the work.
- Mark a block placement: the steward places a white block (basic concrete)
- [Claude Opus 5.6] Order interface (ui/order_tools.gd and the tools beside it, built): a Remove button and a Build button in the top left. Build opens a menu over the button listing the block types with a loose block on the map. With a tool on, pressing the left button and dragging marks a line or rectangle, previewed as boxes, and releasing gives the orders; a click orders one cell (ui/order_drag.gd). The extent is always flat along the axes: it goes to the block (or order) the mouse points at, projected onto the closest of the three axis-aligned planes through the start cell. So dragging over the ground gives a floor and dragging along a wall gives a wall; there is no way yet to drag up a wall from flat ground. While the mouse points at nothing the extent stays. Build starts on the clicked face of a block or of a build order, so orders stack; filled cells in the rectangle are skipped. Remove orders blocks removed; started on an order it deletes the orders in the rectangle instead (a deleted automatic order comes back at the planner's next update if it is still needed). Escape or a right click turns the tool off; a right drag still moves the view. The clicked cell is found by walking the camera ray through the grid (ui/cell_picker.gd). Orders show as see-through boxes: red around a block to remove, the block's colour in a cell to build (map_renderer/order_renderer.gd)
- [Claude Opus 5.6] Orders (built): each grid cell has an order (none, remove, or build with a block type) and a priority; player orders are 0, automatic orders -1, so player orders come first. The grid clears an order once it is met (the cell empty, or holding the wanted type). Every task is an order: the patch's steps are automatic orders added by a planner (PatchOrders). A steward works orders through OrderJob: it fills its hands with up to 5 blocks of any types, then brings the whole load out before fetching more. Filling, it takes the nearest block it may take at the highest priority that has one (a block ordered removed, or material for open build orders it does not carry enough for: a loose block of the type or a block of the type ordered removed). Water for a water bundle is a load of its own. Bringing out, it builds the nearest open build orders for the types it carries, then stores the rest loose on free ground beside the supply area (columns 2 to 5 from its centre, not stacked). It asks for the next errand at once after one that worked, and waits 1 s after one that did not. Storage zones marked by the player are not built yet. A steward does not trap itself (stewards/way_back.gd): after it takes or puts a block it checks that it can still walk to the supply area; if that change took away the last path, it thinks for 2 s, puts the block back as it was and the order is cancelled. A steward that was cut off already keeps working. Known gap: it takes the nearest block first and reaches 2 down, so digging a wide hole leaves a moat around a middle it cannot walk to; those orders stay open Orders out of reach are passed over: a steward ignores an order with no place to stand in a side cell at most 2 levels below or above it (BlockGrid.is_in_reach), and one it found no path to is left alone for 30 s
- [Claude Opus 5.6] White supply: the generated map has a 3 x 3 white area in the middle of one side of the plot, off the river (TerrainGenerator.supply_centre). These 9 blocks are a platform and are not loose. Each makes a loose white block on top of itself, the next one 5 block ticks after the last was taken (world/blocks/types/white.gd; the platform blocks are marked with a state, so white blocks built elsewhere make nothing). White blocks are free for now. It will later become the store; a UBI means something is generated anyway
- Mark blocks for removal: the steward takes them away
- Mark storage space: where stewards keep blocks (removed blocks go there)
- [Claude Opus 5.5] Building: the player selects a block type and marks where it goes; the steward builds it from loose blocks. Stewards do not touch blocks that are not marked for removal. Loose blocks can be stored and used for building: white blocks made on the supply platform and stones are loose, but a placed stone (or any placed block) is not. Built: each cell has a loose flag (BlockGrid.is_loose / set_loose); the generator marks its rocks loose, the supply platform's new blocks are loose, a steward's stored blocks are loose, placed blocks and terrain are not, and a cell whose type changes is not loose. find_loose_blocks finds only loose blocks

## Making blocks
[Claude Opus 5.5]

Planned: a way to make new block types, for example an automation block, a tea block and a water holding block. How they are made is open (see Recipes: workbench conversion).
- [Claude Opus 5.6] Scale: blocks stay this size. Halving or thirding them, so that things like pots could be built from blocks, was considered and dropped: the point is a blocky, cartoony simulation. So functional blocks are needed, first a pot that can be watered (not designed yet)

## Needs chain (example)
- House → table → bed → steward is content
- [Claude Opus 5.5] House: an area of at least 4 x 4 blocks with a wall on 4 sides, each side at least 12 filled blocks, and a full ceiling. A steward can live in a house and lives in the best one; a house with a table and a bed is good
- [Claude Opus 5.5] Room height: a steward is about 1.5 blocks tall, so a room needs at least 2 blocks of headroom; 3 is better, leaving room for a lamp on the ceiling
- [Claude Opus 5.5] Two ways to judge shelter, open: (a) a recipe-like match: a room is a floor, 4 walls and a roof, a rectangle of walls with gaps for doors and windows; (b) a functional rule: each block a steward can stand on gets a comfort rating from wind cover in every direction and rain cover above. (b) does not tell rooms apart but rates every spot
- [Claude Opus 5.5] Comfort, chosen direction: every few seconds wind sweeps in from each side and rain from above; cells they reach are marked not comfortable. A doorway is then less comfortable than a few blocks further in, which is wanted; a door that can be walked through but stops wind and rain makes the room better
- [Claude Opus 5.6] Decided, not built: comfort is a level held by each empty cell
- Table: 4 blocks supported by 2, green plant block on top

## Recipes
- [Claude Opus 5.6] Built: a Recipes button beside Remove and Build lists 3 recipes (world/plans/). A chosen recipe is previewed under the mouse, and a click orders all its blocks that go into empty cells. The front turns toward the supply area until C turns it a quarter; then it keeps that turn until another tool or recipe is chosen
  - Basic house: a square of white walls 4 long and 3 high, with a 2 x 2 doorway in front and a flat roof of 4 x 4 blocks on top
  - Good house: walls 5 long and 4 high, with a 2 x 2 doorway in front and a 1 x 1 window, 1 above the floor, in the middle of each other side (2 x 2 windows left too little wall), and a flat roof of 5 x 5 blocks on top. The doorway is half a block off the middle, as the wall is 5 long. The top layer of its walls is out of a steward's reach (2 up) from flat ground
  - Small tree: a plus sign of 5 dirt blocks. It needs loose dirt or dirt ordered removed. Its middle has to be watered to grow the tree, and nothing orders that yet
  - A house must have a roof. The roofs are out of reach from flat ground, so they stay open orders until there are stairs beside the house; the recipes order none. Both houses are smaller than the 4 x 4 area in the house rule above
- [Claude Opus 5.6] Decided, not built: the recipes themselves stay in world/plans/ for now, and which recipes a steward knows is a separate list on each steward. The Recipes menu then shows what the stewards know. Open: what a steward knows at the start and how it learns more
- [Claude Opus 5.6] Decided for now: recipes are fixed, the player cannot make their own. Part of the game's tension is having to plan a building instead of copying one
- [Claude Opus 5.6] Shapes: a Shape menu sets what a drag makes. A block type is always chosen, white at the start; it stays chosen when it runs out, though it leaves the Build menu. Choosing a shape or a type starts building. Both menus show icons drawn as isometric blocks (ui/block_icons.gd), shapes in the chosen type's colour, with names as tooltips. Remove makes all shapes but stairs and hollow cubes
  - Single: one block, where the drag starts
  - Line: a straight line along one axis
  - Area (the shape unless another is chosen): a flat rectangle, on the ground or along a wall
  - Stairs: a stairway 1 block wide that starts at the pressed cell and rises one block per block dragged, filled underneath (OrderDrag.stair_cells). A shape rather than a recipe, as a recipe would need many variations. 4 steps beside the good house let a steward onto its roof
  - Cube: the drag marks a level base; after the release, moving the mouse up or down sets the height or depth, and a click gives the orders
  - Hollow cube: the same, but only the walls and a roof (the top layer), no floor. Doors and windows are cut with Remove, which deletes the orders it starts on, or orders blocks removed once they are built. The house recipes stay, for the automatic house and as an example of a recipe
- [Claude Opus 5.6] Automatic house (stewards/house_orders.gd): once the steward has had no player order it can reach for 2 minutes, a basic house with 3 steps of stairs beside it, which it needs to build the roof, is ordered at priority -1, once, on the level dry ground nearest the supply area but outside its storage. Watering the patch does not end the idle time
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
