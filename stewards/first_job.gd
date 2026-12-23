## First job: a steward builds one wet patch of soil in the map centre.
##
## Steps, one errand each: pick up a loose stone, place it on the ground in the
## centre column, pick up a loose dirt or green block, place it on the stone,
## take a load of water, pour it on the dirt as a water bundle. Then it waits
## until the dirt is no longer watered and goes back to taking water. A
## failed step is retried on the next call to [method next]. A loose block
## has an empty cell on top.
class_name FirstJob
extends RefCounted

## The steps in order; WAIT_FOR_DRY gives no errand until the dirt dries,
## then goes back to FETCH_WATER.
enum Step { FETCH_STONE, PLACE_STONE, FETCH_DIRT, PLACE_DIRT, FETCH_WATER, POUR_WATER, WAIT_FOR_DRY }

## The step whose errand [method next] gives.
var step := Step.FETCH_STONE

var _grid: BlockGrid
var _water: Water
## Column (x, y) where the patch is built.
var _centre: Vector2i
## Cell where the stone was placed.
var _stone: Vector3i


## Creates the job.
##
## [param grid]: The block grid.
## [param water]: The water.
## [param centre]: The column (x, y) to build on.
func _init(grid: BlockGrid, water: Water, centre: Vector2i) -> void:
	_grid = grid
	_water = water
	_centre = centre


## Gives a steward the errand for the current step, if it has one now.
##
## [param steward]: The idle steward.
func next(steward: Steward) -> void:
	match step:
		Step.FETCH_STONE:
			_fetch(steward, [BlockType.GRAY])
		Step.PLACE_STONE:
			_place(steward, _ground(_centre), _place_stone.bind(steward))
		Step.FETCH_DIRT:
			_fetch(steward, [BlockType.BROWN, BlockType.GREEN])
		Step.PLACE_DIRT:
			_place(steward, _stone + Vector3i(0, 0, 1), steward.place)
		Step.FETCH_WATER:
			steward.run_errand(_water.visible_cells(), _has_water, _then(steward.take_water))
		Step.POUR_WATER:
			_place(steward, _stone + Vector3i(0, 0, 2), steward.pour)
		Step.WAIT_FOR_DRY:
			if _is_dirt_dry():
				step = Step.FETCH_WATER
				next(steward)


## Sends a steward for the nearest loose block of one of some types.
##
## [param steward]: The steward.
## [param types]: The wanted block types.
func _fetch(steward: Steward, types: Array) -> void:
	var targets := _grid.find_loose_blocks(PackedByteArray(types))
	steward.run_errand(targets, _is_loose.bind(types), _then(steward.pick_up))


## Sends a steward to act on a spot, if the spot is free.
##
## [param steward]: The steward.
## [param spot]: The cell to act on.
## [param action]: Callable(Vector3i) to call with the spot.
func _place(steward: Steward, spot: Vector3i, action: Callable) -> void:
	if _is_free_spot(spot, spot):
		steward.run_errand([spot], _is_free_spot.bind(spot), _then(action))


## Wraps an action to advance [member step] after it runs.
##
## [param action]: Callable(Vector3i).
##
## Returns: Callable(Vector3i) that calls the action, then advances the step.
func _then(action: Callable) -> Callable:
	return func(target: Vector3i) -> void:
		action.call(target)
		step += 1


## Places the stone and remembers where.
##
## [param target]: The cell to place into.
## [param steward]: The steward carrying the stone.
func _place_stone(target: Vector3i, steward: Steward) -> void:
	steward.place(target)
	_stone = target


## Whether a cell holds a loose block of one of some types.
##
## [param cell]: The cell.
## [param types]: The wanted block types.
##
## Returns: True if the cell holds such a block with nothing on top.
func _is_loose(cell: Vector3i, types: Array) -> bool:
	return types.has(_grid.get_block(cell)) and _grid.get_block(cell + Vector3i(0, 0, 1)) == BlockType.EMPTY


## Whether a cell is the spot, empty and on top of a block.
##
## [param cell]: The cell.
## [param spot]: The one cell that may match.
##
## Returns: True if the cell is the spot, empty and on a block.
func _is_free_spot(cell: Vector3i, spot: Vector3i) -> bool:
	return cell == spot and _grid.get_block(spot) == BlockType.EMPTY \
		and _grid.get_block(spot - Vector3i(0, 0, 1)) != BlockType.EMPTY


## Whether the dirt on the stone is no longer watered and has no water bundle
## on it waiting to soak in.
##
## Returns: True if the dirt is dry.
func _is_dirt_dry() -> bool:
	var dirt := _stone + Vector3i(0, 0, 1)
	return _grid.get_state(dirt, SoilBlock.WATERING_STATE) == 0 \
		and _grid.get_block(dirt + Vector3i(0, 0, 1)) != BlockType.WATER_BUNDLE


## Whether a cell is drawn as water.
##
## [param cell]: The cell.
##
## Returns: True if the cell holds at least [constant Water.VISIBLE_AMOUNT] units.
func _has_water(cell: Vector3i) -> bool:
	return _water.is_visible(cell)


## The empty cell above the top block of a column, searching down from the top.
##
## [param column]: The column (x, y).
##
## Returns: The cell above the top block; z = 0 for an empty column.
func _ground(column: Vector2i) -> Vector3i:
	# Cells outside the grid read as empty.
	var cell := Vector3i(column.x, column.y, _grid.size.z)
	while cell.z > 0 and _grid.get_block(cell - Vector3i(0, 0, 1)) == BlockType.EMPTY:
		cell.z -= 1
	return cell
