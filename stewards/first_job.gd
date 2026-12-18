## First job: a steward builds one wet patch of soil in the map centre.
##
## Steps, each an errand (see Steward.run_errand):
## 1. Pick up the nearest stone (gray block with nothing on top).
## 2. Place it on the ground in the centre column.
## 3. Pick up the nearest dirt or green block with nothing on top.
## 4. Place it on the stone.
## 5. Take up to a load of water (Steward.WATER_LOAD) from the nearest cell
##    with visible water.
## 6. Pour it on the dirt.
## A step that fails (nothing found, or the target changed on the way) is
## asked for again; the job then moves on only once it succeeds. Each errand
## gets its candidate target cells: loose blocks from the grid's fast scan
## (BlockGrid.find_loose_blocks), the cells drawn as water, or the one spot
## to place into when it is free. With no candidates there is no search.
class_name FirstJob
extends RefCounted

enum Step { FETCH_STONE, PLACE_STONE, FETCH_DIRT, PLACE_DIRT, FETCH_WATER, POUR_WATER, DONE }

var step := Step.FETCH_STONE

var _grid: BlockGrid
var _water: Water
var _centre: Vector2i
var _stone: Vector3i


func _init(grid: BlockGrid, water: Water, centre: Vector2i) -> void:
	_grid = grid
	_water = water
	_centre = centre


## Gives `steward` the errand for the current step.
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


## Sends `steward` for the nearest loose block of one of `types`.
func _fetch(steward: Steward, types: Array) -> void:
	var targets := _grid.find_loose_blocks(PackedByteArray(types))
	steward.run_errand(targets, _is_loose.bind(types), _then(steward.pick_up))


## Sends `steward` to `spot` to call `action` there, if the spot is free.
func _place(steward: Steward, spot: Vector3i, action: Callable) -> void:
	if _is_free_spot(spot, spot):
		steward.run_errand([spot], _is_free_spot.bind(spot), _then(action))


## `action` followed by moving on to the next step.
func _then(action: Callable) -> Callable:
	return func(target: Vector3i) -> void:
		action.call(target)
		step += 1


func _place_stone(target: Vector3i, steward: Steward) -> void:
	steward.place(target)
	_stone = target


## Whether `cell` holds one of `types` with nothing on top of it.
func _is_loose(cell: Vector3i, types: Array) -> bool:
	return types.has(_grid.get_block(cell)) and _grid.get_block(cell + Vector3i(0, 0, 1)) == BlockType.EMPTY


## Whether `cell` is `spot` and is empty with a block under it.
func _is_free_spot(cell: Vector3i, spot: Vector3i) -> bool:
	return cell == spot and _grid.get_block(spot) == BlockType.EMPTY \
		and _grid.get_block(spot - Vector3i(0, 0, 1)) != BlockType.EMPTY


func _has_water(cell: Vector3i) -> bool:
	return _water.amount(cell) >= Water.VISIBLE_AMOUNT


## The lowest empty cell above the top block of a column.
func _ground(column: Vector2i) -> Vector3i:
	var cell := Vector3i(column.x, column.y, _grid.size.z)
	while cell.z > 0 and _grid.get_block(cell - Vector3i(0, 0, 1)) == BlockType.EMPTY:
		cell.z -= 1
	return cell
