## Order job: a steward works through the orders on the grid, highest
## priority first.
##
## Orders live on the grid ([method BlockGrid.set_order]): remove a block, or
## build a block of a type in an empty cell. Player orders have priority
## [constant PLAYER_PRIORITY], automatic orders [constant AUTOMATIC_PRIORITY].
## With empty hands the steward takes the nearest block it may take at the
## highest priority that has one: a block ordered removed, or material for an
## open build order (a loose block of the wanted type, a block of that type
## ordered removed, or water for a water bundle). With a block in hand it
## builds it into the nearest open build order for its type; with none, it
## stores it as a loose block on free ground beside the supply area. Stewards
## take no other blocks. Before each errand the job asks its
## [member planners] to add their automatic orders.
class_name OrderJob
extends RefCounted

## Priority of orders the player gives.
const PLAYER_PRIORITY := 0
## Priority of orders a planner adds, lower than any player order.
const AUTOMATIC_PRIORITY := -1
## Columns of free ground used for storage, as the largest distance (in x or y)
## from the supply area's centre column; the supply area itself is within 1.
const STORE_RADIUS := 5

## Objects with update() -> void that add automatic orders, such as
## [PatchOrders]; asked before each errand.
var planners: Array = []

var _grid: BlockGrid
var _water: Water
## Centre cell of the supply area's top layer.
var _supply_centre: Vector3i


## Creates the job.
##
## [param grid]: The block grid.
## [param supply_centre]: Centre cell of the supply area's top layer
## ([member TerrainGenerator.supply_centre]).
func _init(grid: BlockGrid, supply_centre: Vector3i) -> void:
	_grid = grid
	_water = grid.get_water()
	_supply_centre = supply_centre


## Gives a steward its next errand: deliver what it carries, or take a block
## or water for the highest-priority orders it can work on.
##
## [param steward]: The idle steward.
func next(steward: Steward) -> void:
	for planner in planners:
		planner.update()
	if steward.carrying == BlockType.EMPTY:
		_take_for_orders(steward)
	else:
		_deliver(steward)


## Lists the block types a build order can use now: those with a loose block
## on the map, water bundles left out.
##
## [param grid]: The block grid.
##
## Returns: The block types.
static func available_types(grid: BlockGrid) -> Array[int]:
	var types: Array[int] = []
	for type in BlockType.drawable_types():
		if type != BlockType.WATER_BUNDLE and not grid.find_loose_blocks(PackedByteArray([type])).is_empty():
			types.append(type)
	return types


## Sends a steward for the nearest block or water it may take at the highest
## priority that has any.
##
## [param steward]: The steward, hands empty.
func _take_for_orders(steward: Steward) -> void:
	var orders_by_priority := {}
	for cell in _grid.find_orders():
		orders_by_priority.get_or_add(_grid.get_order_priority(cell), []).append(cell)
	var priorities := orders_by_priority.keys()
	priorities.sort()
	priorities.reverse()
	for priority in priorities:
		var targets := _takeable_cells(orders_by_priority[priority])
		if not targets.is_empty():
			steward.run_errand(targets, _is_takeable.bind(_wanted_types(orders_by_priority[priority])), _take.bind(steward))
			return


## Sends a steward to build what it carries into the nearest open build order
## for it, or to store a block with no such order.
##
## [param steward]: The steward, carrying a block or water.
func _deliver(steward: Steward) -> void:
	var build_type := BlockType.WATER_BUNDLE if steward.carrying == BlockType.BLUE else steward.carrying
	var spots := _open_builds(build_type)
	if not spots.is_empty():
		var action := steward.pour if build_type == BlockType.WATER_BUNDLE else steward.place
		steward.run_errand(spots, _is_open_build.bind(build_type), action)
	elif build_type != BlockType.WATER_BUNDLE:
		steward.run_errand(_store_spots(), _is_store_spot, steward.put_down)


## Lists what a steward may take for some orders: the blocks ordered removed,
## and the material for the open build orders among them.
##
## [param orders]: Cells with orders of one priority.
##
## Returns: The cells to take a block or water from.
func _takeable_cells(orders: Array) -> Array:
	var wanted_types := _wanted_types(orders)
	var targets := []
	for cell: Vector3i in orders:
		if _grid.get_order(cell) == BlockGrid.ORDER_REMOVE and _has_free_top(cell):
			targets.append(cell)
	for type: int in wanted_types:
		if type == BlockType.WATER_BUNDLE:
			targets.append_array(_water.visible_cells())
		else:
			targets.append_array(_grid.find_loose_blocks(PackedByteArray([type])))
			for cell: Vector3i in _grid.find_orders():
				if _grid.get_order(cell) == BlockGrid.ORDER_REMOVE and _grid.get_block(cell) == type and _has_free_top(cell):
					targets.append(cell)
	return targets


## Lists the block types the open build orders among some orders want.
##
## [param orders]: Cells with orders.
##
## Returns: The wanted types, each once.
func _wanted_types(orders: Array) -> Array[int]:
	var wanted_types: Array[int] = []
	for cell: Vector3i in orders:
		var type := _grid.get_order_type(cell)
		if _is_open_build(cell, type) and not wanted_types.has(type):
			wanted_types.append(type)
	return wanted_types


## Whether a steward may still take from a cell: a block ordered removed, a
## loose block of a wanted type, a block of a wanted type ordered removed, or
## water when a water bundle is wanted.
##
## [param cell]: The cell.
## [param wanted_types]: The types the open build orders want.
##
## Returns: True if it may take from the cell.
func _is_takeable(cell: Vector3i, wanted_types: Array[int]) -> bool:
	if wanted_types.has(BlockType.WATER_BUNDLE) and _water.is_visible(cell):
		return true
	if not _has_free_top(cell):
		return false
	var type := _grid.get_block(cell)
	if _grid.get_order(cell) == BlockGrid.ORDER_REMOVE:
		return type != BlockType.EMPTY
	return wanted_types.has(type) and _grid.is_loose(cell)


## Takes from a cell: water if it holds visible water, else its block.
##
## [param target]: The cell.
## [param steward]: The steward.
func _take(target: Vector3i, steward: Steward) -> void:
	if _water.is_visible(target):
		steward.take_water(target)
	else:
		steward.pick_up(target)


## Lists the open build orders for a block type.
##
## [param type]: The block type.
##
## Returns: The cells of those orders.
func _open_builds(type: int) -> Array:
	var spots := []
	for cell: Vector3i in _grid.find_orders():
		if _is_open_build(cell, type):
			spots.append(cell)
	return spots


## Whether a cell has a build order for a type and is still empty.
##
## [param cell]: The cell.
## [param type]: The block type.
##
## Returns: True if a block of that type can be built there.
func _is_open_build(cell: Vector3i, type: int) -> bool:
	return _grid.get_order(cell) == BlockGrid.ORDER_BUILD and _grid.get_order_type(cell) == type \
		and _grid.get_block(cell) == BlockType.EMPTY


## Lists free storage spots around the supply area.
##
## Returns: The cells of the spots.
func _store_spots() -> Array:
	var spots := []
	for dy in range(-STORE_RADIUS, STORE_RADIUS + 1):
		for dx in range(-STORE_RADIUS, STORE_RADIUS + 1):
			if maxi(absi(dx), absi(dy)) < 2:
				continue
			var spot := _ground(Vector2i(_supply_centre.x + dx, _supply_centre.y + dy))
			if _is_store_spot(spot):
				spots.append(spot)
	return spots


## Whether a cell is a free storage spot: inside the grid, empty, dry, with no
## order, and on a block that is not itself stored (loose), so blocks are not
## stacked.
##
## [param cell]: The cell.
##
## Returns: True if a block can be stored there.
func _is_store_spot(cell: Vector3i) -> bool:
	var below := cell - Block.UP
	return _grid.contains(cell) and _grid.get_block(cell) == BlockType.EMPTY \
		and _grid.get_order(cell) == BlockGrid.ORDER_NONE and not _water.is_visible(cell) \
		and _grid.get_block(below) != BlockType.EMPTY and not _grid.is_loose(below)


## Whether the cell above a cell is empty.
##
## [param cell]: The cell.
##
## Returns: True if nothing is on top.
func _has_free_top(cell: Vector3i) -> bool:
	return _grid.get_block(cell + Block.UP) == BlockType.EMPTY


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
