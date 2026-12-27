## House orders: automatic orders for one basic house, once a steward is idle.
##
## When a steward has had no player order to work on for
## [constant IDLE_SECONDS], the basic house ([method HouseRecipe.basic]) is
## ordered with priority [constant OrderJob.AUTOMATIC_PRIORITY] on the level
## ground nearest the supply area, with its doorway facing that area. It is
## ordered once; with no such ground, it looks again after the same time.
class_name HouseOrders
extends RefCounted

## Seconds without player orders before the house is ordered.
const IDLE_SECONDS := 120.0
## Columns kept free between the house and the storage around the supply area.
const STORAGE_GAP := 2
## Places tried with one path search, to keep the look for ground fast.
const PLACES_PER_SEARCH := 16

var _grid: BlockGrid
## Centre cell of the supply area's top layer.
var _supply_centre: Vector3i
var _recipe := HouseRecipe.basic()
var _is_ordered := false
## Idle time at which to look for ground next.
var _next_look := IDLE_SECONDS


## Creates the plan.
##
## [param grid]: The block grid.
## [param supply_centre]: Centre cell of the supply area's top layer.
func _init(grid: BlockGrid, supply_centre: Vector3i) -> void:
	_grid = grid
	_supply_centre = supply_centre


## Orders the house if the steward has been idle long enough.
##
## [param steward]: The steward asking for work.
func update(steward: Steward) -> void:
	var idle_seconds := steward.idle_seconds()
	if idle_seconds < IDLE_SECONDS:
		_next_look = IDLE_SECONDS
	if _is_ordered or idle_seconds < _next_look:
		return
	_next_look = idle_seconds + IDLE_SECONDS
	var house_blocks := _find_site(steward.cell)
	if not house_blocks.is_empty():
		Recipe.order(_grid, house_blocks, OrderJob.AUTOMATIC_PRIORITY)
		_is_ordered = true


## Finds the house's place: the nearest to the supply area, outside its
## storage, where the house stands on level ground that a steward can walk to.
##
## [param steward_cell]: The cell the steward stands in.
##
## Returns: Cell to block type of the placed house; empty if there is no place.
func _find_site(steward_cell: Vector3i) -> Dictionary[Vector3i, int]:
	var supply_column := Vector2i(_supply_centre.x, _supply_centre.y)
	var columns: Array[Vector2i] = []
	for y in _grid.size.y:
		for x in _grid.size.x:
			columns.append(Vector2i(x, y))
	columns.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.distance_squared_to(supply_column) < b.distance_squared_to(supply_column))
	# Column to ground cell, so each column is searched once.
	var ground_cells := {}
	var places: Array[Vector3i] = []
	for column in columns:
		var cell := _ground(column, ground_cells)
		if _is_site(cell, _house_at(cell), ground_cells):
			places.append(cell)
		if places.size() == PLACES_PER_SEARCH or column == columns[-1]:
			if not _grid.find_path(steward_cell, places).is_empty():
				for place in places:
					if not _grid.find_path(steward_cell, [place]).is_empty():
						return _house_at(place)
			places.clear()
	return {}


## The house placed in a cell, its doorway toward the supply area.
##
## [param cell]: The cell.
##
## Returns: Cell to block type.
func _house_at(cell: Vector3i) -> Dictionary[Vector3i, int]:
	return _recipe.placed_at(cell, Recipe.turns_toward(cell, _supply_centre))


## Whether a placed house fits: its ground, inside too, is level, dry and free
## of orders, and so is the ground one block around it, which may be one higher
## but not lower: the top corners would be out of reach from there.
##
## [param cell]: The cell the house is placed in.
## [param house_blocks]: The placed house.
## [param ground_cells]: Ground cells found so far, by column.
##
## Returns: True if it fits.
func _is_site(cell: Vector3i, house_blocks: Dictionary[Vector3i, int], ground_cells: Dictionary) -> bool:
	var low := Vector2i(cell.x, cell.y)
	var high := low
	for block_cell in house_blocks:
		low = low.min(Vector2i(block_cell.x, block_cell.y))
		high = high.max(Vector2i(block_cell.x, block_cell.y))
	var house_area := Rect2i(low, high - low + Vector2i.ONE)
	var area := house_area.grow(1)
	if not Rect2i(0, 0, _grid.size.x, _grid.size.y).encloses(area):
		return false
	var supply_column := Vector2i(_supply_centre.x, _supply_centre.y)
	if house_area.grow(STORAGE_GAP + OrderJob.STORE_RADIUS).has_point(supply_column):
		return false
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var ground := _ground(Vector2i(x, y), ground_cells)
			var highest_step := 0 if house_area.has_point(Vector2i(x, y)) else 1
			if ground.z < cell.z or ground.z > cell.z + highest_step or not _is_free_ground(ground):
				return false
	return true


## Whether a ground cell is dry, without an order, and on soil or stone that is
## not loose.
##
## [param ground]: The empty cell above the ground.
##
## Returns: True if it can be built on.
func _is_free_ground(ground: Vector3i) -> bool:
	var below := ground - Block.UP
	return [BlockType.BROWN, BlockType.GREEN, BlockType.GRAY].has(_grid.get_block(below)) \
		and not _grid.is_loose(below) and _grid.get_order(below) == BlockGrid.ORDER_NONE \
		and _grid.get_order(ground) == BlockGrid.ORDER_NONE and not _grid.get_water().is_visible(ground)


## The empty cell above a column's top block, remembered between calls.
##
## [param column]: The column (x, y).
## [param ground_cells]: Ground cells found so far, by column; added to.
##
## Returns: The cell.
func _ground(column: Vector2i, ground_cells: Dictionary) -> Vector3i:
	if not ground_cells.has(column):
		ground_cells[column] = OrderJob.ground_cell(_grid, column)
	return ground_cells[column]
