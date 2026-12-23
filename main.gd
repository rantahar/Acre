## Main scene: generates a map, runs the water and block rules, draws the
## blocks and water and places a steward at work.
extends Node3D

## Grid size in blocks, z up.
const MAP_SIZE := Vector3i(64, 64, 16)
## Map seed; -1 makes a new random map on every run.
const MAP_SEED := -1
## Map kind, a TerrainGenerator.Kind value; -1 picks one from the seed.
const MAP_KIND := -1
## Real time per water tick, in seconds.
const TICK_SECONDS := 0.125
## Real time per block tick, in seconds.
const BLOCK_TICK_SECONDS := 1.0

var _grid: BlockGrid
var _water: Water
var _rules: BlockRules
## Real time since the last water tick, in seconds.
var _since_tick := 0.0
## Real time since the last block tick, in seconds.
var _since_block_tick := 0.0

@onready var _renderer: BlockRenderer = $BlockRenderer
@onready var _water_renderer: WaterRenderer = $WaterRenderer
@onready var _camera: OrbitCamera = $Camera3D


## Generates the map, draws it, aims the camera, adds the steward and prints
## the seed.
func _ready() -> void:
	var generator := TerrainGenerator.new()
	generator.size = MAP_SIZE
	generator.map_seed = MAP_SEED if MAP_SEED >= 0 else randi()
	generator.kind = MAP_KIND
	print("Map seed: %d" % generator.map_seed)
	_grid = generator.generate()
	_renderer.show_grid(_grid)
	_water = Water.create(_grid)
	_rules = BlockRules.new(_grid, _water)
	var centre := Vector3i(MAP_SIZE.x / 2, MAP_SIZE.y / 2, generator.base_height)
	_camera.focus_on(BlockRenderer.to_world(centre))
	_add_steward(Vector2i(centre.x, centre.y))


## Runs at most one block tick per frame, every [constant BLOCK_TICK_SECONDS],
## and redraws the blocks if any changed; then at most one water tick, every
## [constant TICK_SECONDS], and redraws the water.
##
## [param delta]: Seconds since the last frame.
func _process(delta: float) -> void:
	_since_block_tick += delta
	if _since_block_tick >= BLOCK_TICK_SECONDS:
		_since_block_tick = fmod(_since_block_tick, BLOCK_TICK_SECONDS)
		if _rules.update():
			_renderer.show_grid(_grid)
	_since_tick += delta
	if _since_tick >= TICK_SECONDS:
		_since_tick = fmod(_since_tick, TICK_SECONDS)
		_water.tick()
		_water_renderer.show_water(_water, _grid)


## Places a steward on top of a column with its first job, building there.
##
## [param column]: The column.
func _add_steward(column: Vector2i) -> void:
	var cell := Vector3i(column.x, column.y, MAP_SIZE.z - 1)
	while cell.z > 0 and _grid.get_block(cell - Vector3i(0, 0, 1)) == BlockType.EMPTY:
		cell.z -= 1
	_grid.clearance = Steward.CLEARANCE
	var steward := Steward.new(_grid, _water, cell)
	steward.job = FirstJob.new(_grid, _water, column)
	steward.blocks_changed.connect(_renderer.show_grid.bind(_grid))
	add_child(steward)
