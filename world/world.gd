## World: the map and everything that happens on it by itself.
##
## Makes the map, holds its grid and runs the water and block ticks. Its signals
## tell of every change on the map; other modules that change the grid have their
## changes announced here too (connected in main.gd).
class_name World
extends Node

## Emitted after blocks have changed; orders may have been met by it.
signal blocks_changed
## Emitted after the water has moved.
signal water_changed
## Emitted when orders may have changed while the blocks have not.
signal orders_changed

## Grid size in blocks, z up.
const MAP_SIZE := Vector3i(64, 64, 80)
## Map seed; -1 makes a new random map on every run.
const MAP_SEED := -1
## Map kind, a [enum TerrainGenerator.Kind] value; -1 picks one from the seed.
const MAP_KIND := -1
## Real time per water tick, in seconds.
const TICK_SECONDS := 0.125
## Real time per block tick, in seconds.
const BLOCK_TICK_SECONDS := 1.0

## The block grid, with its water and orders. Null before [method generate].
var grid: BlockGrid
## Cell in the middle of the map, at the height of the low ground.
var centre: Vector3i
## Centre cell of the supply area's top layer.
var supply_centre: Vector3i

var _rules: BlockRules
## Real time since the last water tick, in seconds.
var _since_tick := 0.0
## Real time since the last block tick, in seconds.
var _since_block_tick := 0.0


## Makes the map and prints its seed. Call once, before the first frame.
func generate() -> void:
	var generator := TerrainGenerator.new()
	generator.size = MAP_SIZE
	generator.map_seed = MAP_SEED if MAP_SEED >= 0 else randi()
	generator.kind = MAP_KIND
	print("Map seed: %d" % generator.map_seed)
	grid = generator.generate()
	centre = Vector3i(MAP_SIZE.x / 2, MAP_SIZE.y / 2, generator.base_height)
	supply_centre = generator.supply_centre
	_rules = BlockRules.new(grid, grid.get_water())


## Runs at most one block tick per frame, every [constant BLOCK_TICK_SECONDS],
## then at most one water tick, every [constant TICK_SECONDS].
##
## [param delta]: Seconds since the last frame.
func _process(delta: float) -> void:
	_since_block_tick += delta
	if _since_block_tick >= BLOCK_TICK_SECONDS:
		_since_block_tick = fmod(_since_block_tick, BLOCK_TICK_SECONDS)
		if _rules.update():
			blocks_changed.emit()
		else:
			# Stewards add their automatic orders without a signal.
			orders_changed.emit()
	_since_tick += delta
	if _since_tick >= TICK_SECONDS:
		_since_tick = fmod(_since_tick, TICK_SECONDS)
		grid.get_water().tick()
		water_changed.emit()
