## Patch orders: automatic orders for one wet patch of soil in the map centre.
##
## The plan behind the first steward job, given as orders of priority
## [constant OrderJob.AUTOMATIC_PRIORITY] for an [OrderJob]: build a stone on
## the ground in the centre column, then a dirt block on the stone, with a
## dirt block from the ground ordered removed to build it from, then a water
## bundle on the dirt whenever the dirt is dry. Nothing is ordered while a
## block (such as a tree) takes the bundle's cell.
class_name PatchOrders
extends RefCounted

var _grid: BlockGrid
## Cell for the stone: the ground in the centre column when the plan started.
var _stone: Vector3i
## Dirt block ordered removed for the patch; (-1, -1, -1) when none.
var _dug := NO_CELL

## No cell.
const NO_CELL := Vector3i(-1, -1, -1)


## Creates the plan.
##
## [param grid]: The block grid.
## [param centre]: The column (x, y) to build on.
func _init(grid: BlockGrid, centre: Vector2i) -> void:
	_grid = grid
	_stone = _ground(centre)


## The cell of the patch's dirt block.
##
## Returns: The cell above the stone.
func dirt_cell() -> Vector3i:
	return _stone + Block.UP


## Whether the patch's dirt is in place and watered, or has a water bundle on
## it waiting to soak in.
##
## Returns: True if the patch is watered.
func is_watered() -> bool:
	var dirt := dirt_cell()
	return [BlockType.BROWN, BlockType.GREEN].has(_grid.get_block(dirt)) and not _is_dirt_dry()


## Adds the orders the patch needs now: the stone, else the dirt and a dirt
## block to take it from, else a water bundle if the dirt is dry.
func update() -> void:
	if _grid.get_block(_stone) != BlockType.GRAY:
		_order_build(_stone, BlockType.GRAY)
		return
	var dirt := dirt_cell()
	if not [BlockType.BROWN, BlockType.GREEN].has(_grid.get_block(dirt)):
		_order_build(dirt, BlockType.BROWN)
		_order_dug_dirt()
		return
	_dug = NO_CELL
	if _is_dirt_dry() and _grid.get_block(dirt + Block.UP) == BlockType.EMPTY:
		_order_build(dirt + Block.UP, BlockType.WATER_BUNDLE)


## Orders a block built in an empty cell, unless the cell already has an order.
##
## [param cell]: The cell.
## [param type]: The block type.
func _order_build(cell: Vector3i, type: int) -> void:
	if _grid.get_block(cell) == BlockType.EMPTY and _grid.get_order(cell) == BlockGrid.ORDER_NONE:
		_grid.set_order(cell, BlockGrid.ORDER_BUILD, type, OrderJob.AUTOMATIC_PRIORITY)


## Orders the dirt block nearest the patch removed, unless one is ordered or
## was taken and is on its way.
func _order_dug_dirt() -> void:
	if _dug != NO_CELL and (_grid.get_order(_dug) == BlockGrid.ORDER_REMOVE or _grid.get_block(_dug) == BlockType.EMPTY):
		return
	var nearest_dirt := NO_CELL
	for cell in _grid.find_blocks(BlockType.BROWN):
		if _grid.get_block(cell + Block.UP) != BlockType.EMPTY or _grid.get_order(cell) != BlockGrid.ORDER_NONE:
			continue
		if nearest_dirt == NO_CELL or (cell - _stone).length_squared() < (nearest_dirt - _stone).length_squared():
			nearest_dirt = cell
	if nearest_dirt != NO_CELL:
		_grid.set_order(nearest_dirt, BlockGrid.ORDER_REMOVE, 0, OrderJob.AUTOMATIC_PRIORITY)
		_dug = nearest_dirt


## Whether the dirt on the stone is no longer watered and has no water bundle
## on it waiting to soak in.
##
## Returns: True if the dirt is dry.
func _is_dirt_dry() -> bool:
	var dirt := dirt_cell()
	return _grid.get_state(dirt, SoilBlock.WATERING_STATE) == 0 \
		and _grid.get_block(dirt + Block.UP) != BlockType.WATER_BUNDLE


## The empty cell above the top block of a column, searching down from the top.
##
## [param column]: The column (x, y).
##
## Returns: The cell above the top block; z = 0 for an empty column.
func _ground(column: Vector2i) -> Vector3i:
	# Cells outside the grid read as empty.
	var cell := Vector3i(column.x, column.y, _grid.size.z)
	while cell.z > 0 and _grid.get_block(cell - Block.UP) == BlockType.EMPTY:
		cell.z -= 1
	return cell
