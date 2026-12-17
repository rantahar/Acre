## Main scene: generates a map, runs the water and draws both.
extends Node3D

const MAP_SIZE := Vector3i(64, 64, 16)
## Map seed; -1 makes a new random map on every run.
const MAP_SEED := -1
## Map kind (TerrainGenerator.Kind); -1 picks one from the seed.
const MAP_KIND := -1
## Real time per simulation tick, in seconds.
const TICK_SECONDS := 0.125

var _grid: BlockGrid
var _water: Water
var _since_tick := 0.0

@onready var _renderer: BlockRenderer = $BlockRenderer
@onready var _water_renderer: WaterRenderer = $WaterRenderer
@onready var _camera: OrbitCamera = $Camera3D


func _ready() -> void:
	var generator := TerrainGenerator.new()
	generator.size = MAP_SIZE
	generator.map_seed = MAP_SEED if MAP_SEED >= 0 else randi()
	generator.kind = MAP_KIND
	print("Map seed: %d" % generator.map_seed)
	_grid = generator.generate()
	_renderer.show_grid(_grid)
	_water = Water.new(_grid)
	var centre := Vector3i(MAP_SIZE.x / 2, MAP_SIZE.y / 2, generator.base_height)
	_camera.focus_on(BlockRenderer.to_world(centre))


func _process(delta: float) -> void:
	_since_tick += delta
	if _since_tick >= TICK_SECONDS:
		_since_tick = fmod(_since_tick, TICK_SECONDS)
		_water.tick()
		_water_renderer.show_water(_water, _grid)
