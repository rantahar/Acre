## Order job: a steward works through the orders on the grid, highest
## priority first.
##
## Orders live on the grid ([method BlockGrid.set_order]): remove a block, or
## build a block of a type in an empty cell. Player orders have priority
## [constant PLAYER_PRIORITY], automatic orders [constant AUTOMATIC_PRIORITY].
## A steward fills its hands, then brings the load out, and only then fetches
## more. Filling, it takes the nearest block it may take at the highest priority
## that has one, up to [constant Steward.MAX_BLOCKS]: a block ordered removed, or
## material for open build orders it does not carry enough for yet (a loose block
## of the wanted type or a block of that type ordered removed). Water for a water
## bundle is taken with empty hands and is a load of its own. It stops filling
## for a lower priority than the build orders its load serves. Then it builds
## into the nearest open build orders for the types it carries, and stores what
## is left as loose blocks on free ground beside the supply area. Stewards take
## no other blocks. Orders a steward cannot reach are passed over: those with no
## place to stand beside them ([method BlockGrid.is_in_reach]) and those it
## lately found no path to ([method Steward.can_try]). A change that
## would cut the steward off from the supply area is undone and its order
## cancelled ([WayBack]). Before each errand the job asks its [member planners] to add
## their automatic orders.
class_name OrderJob
extends RefCounted

## Priority of orders the player gives.
const PLAYER_PRIORITY := 0
## Priority of orders a planner adds, lower than any player order.
const AUTOMATIC_PRIORITY := -1
## Columns of free ground used for storage, as the largest distance (in x or y)
## from the supply area's centre column; the supply area itself is within 1.
const STORE_RADIUS := 5

## Objects with update(steward: Steward) -> void that add automatic orders,
## such as [PatchOrders]; asked before each errand of a steward.
var planners: Array = []

var _grid: BlockGrid
var _water: Water
## Centre cell of the supply area's top layer.
var _supply_centre: Vector3i
var _way_back: WayBack


## Creates the job.
##
## [param grid]: The block grid.
## [param supply_centre]: Centre cell of the supply area's top layer
## ([member TerrainGenerator.supply_centre]).
func _init(grid: BlockGrid, supply_centre: Vector3i) -> void:
	_grid = grid
	_water = grid.get_water()
	_supply_centre = supply_centre
	_way_back = WayBack.new(grid, supply_centre)


## Gives a steward its next errand: take another block or water for its load, or
## deliver from the load once it is full or nothing more can be taken. A player
## order it may be able to reach ends its idle time.
##
## [param steward]: The idle steward.
func next(steward: Steward) -> void:
	if _reachable_orders(steward).any(func(cell: Vector3i) -> bool: return _grid.get_order_priority(cell) >= PLAYER_PRIORITY):
		steward.restart_idle()
	for planner in planners:
		planner.update(steward)
	if steward.carried_types.is_empty():
		steward.is_delivering = false
	elif not steward.has_room():
		steward.is_delivering = true
	if not steward.is_delivering and not _take_for_orders(steward):
		steward.is_delivering = true
	if steward.is_delivering:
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
## priority that has any, but not below the priority of open build orders for
## what it already carries.
##
## [param steward]: The steward, with room for a block.
##
## Returns: False if there is nothing to take.
func _take_for_orders(steward: Steward) -> bool:
	var orders_by_priority := {}
	for cell: Vector3i in _reachable_orders(steward):
		orders_by_priority.get_or_add(_grid.get_order_priority(cell), []).append(cell)
	var priorities := orders_by_priority.keys()
	priorities.sort()
	priorities.reverse()
	for priority in priorities:
		var orders: Array = orders_by_priority[priority]
		var wanted_types := _wanted_types(orders, steward.carried_types)
		var targets := _takeable_cells(orders, wanted_types).filter(steward.can_try)
		if not targets.is_empty():
			return steward.run_errand(targets, _is_takeable.bind(wanted_types), _take.bind(steward))
		if orders.any(_is_open_build.bind(steward.carried_types)):
			return false
	return false


## Sends a steward to build from its load into the nearest open build order for
## a type it carries, or to store a block when there is no such order.
##
## [param steward]: The steward, carrying blocks or water.
func _deliver(steward: Steward) -> void:
	var is_water := steward.carried_types.has(BlockType.BLUE)
	var build_types := steward.carried_types
	if is_water:
		build_types = [BlockType.WATER_BUNDLE]
	var spots := _reachable_orders(steward).filter(_is_open_build.bind(build_types))
	if not spots.is_empty():
		steward.run_errand(spots, _is_open_build.bind(build_types), _build.bind(steward))
	elif not is_water and not steward.carried_types.is_empty():
		steward.run_errand(_store_spots().filter(steward.can_try), _is_store_spot,
			_way_back.try_change.bind(steward, steward.put_down.bind(steward.carried_types[-1])))


## Builds what a cell's build order wants from a steward's load.
##
## [param target]: The cell with the order.
## [param steward]: The steward.
func _build(target: Vector3i, steward: Steward) -> void:
	var type := _grid.get_order_type(target)
	if type == BlockType.WATER_BUNDLE:
		steward.pour(target)
	else:
		_way_back.try_change(target, steward, steward.place.bind(type))


## Lists the orders a steward may be able to reach.
##
## [param steward]: The steward.
##
## Returns: The cells with those orders.
func _reachable_orders(steward: Steward) -> Array:
	return Array(_grid.find_orders()).filter(func(cell: Vector3i) -> bool:
		return _grid.is_in_reach(cell) and steward.can_try(cell))


## Lists what a steward may take for some orders: the blocks ordered removed,
## and the material for open build orders.
##
## [param orders]: Cells with orders of one priority.
## [param wanted_types]: The types to take for build orders.
##
## Returns: The cells to take a block or water from.
func _takeable_cells(orders: Array, wanted_types: Array[int]) -> Array:
	var targets := []
	for cell: Vector3i in orders:
		if _grid.get_order(cell) == BlockGrid.ORDER_REMOVE and _has_free_top(cell):
			targets.append(cell)
	for type in wanted_types:
		if type == BlockType.WATER_BUNDLE:
			targets.append_array(_water.visible_cells())
		else:
			targets.append_array(_grid.find_loose_blocks(PackedByteArray([type])))
			for cell: Vector3i in _grid.find_orders():
				if _grid.get_order(cell) == BlockGrid.ORDER_REMOVE and _grid.get_block(cell) == type and _has_free_top(cell):
					targets.append(cell)
	return targets


## Lists the block types some orders' open builds want more of than a load
## holds. Water bundles are wanted only with empty hands.
##
## [param orders]: Cells with orders.
## [param carried_types]: Types of the blocks in the load.
##
## Returns: The wanted types, each once.
func _wanted_types(orders: Array, carried_types: Array[int]) -> Array[int]:
	var build_counts := {}
	for cell: Vector3i in orders:
		var type := _grid.get_order_type(cell)
		if _is_open_build(cell, [type]):
			build_counts[type] = build_counts.get(type, 0) + 1
	if not carried_types.is_empty():
		build_counts.erase(BlockType.WATER_BUNDLE)
	var wanted_types: Array[int] = []
	for type: int in build_counts:
		if build_counts[type] > carried_types.count(type):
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
		_way_back.try_change(target, steward, steward.pick_up)


## Whether a cell has a build order for one of some types and is still empty.
##
## [param cell]: The cell.
## [param types]: The block types.
##
## Returns: True if a block of one of those types can be built there.
func _is_open_build(cell: Vector3i, types: Array) -> bool:
	return _grid.get_order(cell) == BlockGrid.ORDER_BUILD and types.has(_grid.get_order_type(cell)) \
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
			var spot := ground_cell(_grid, Vector2i(_supply_centre.x + dx, _supply_centre.y + dy))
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
## [param grid]: The block grid.
## [param column]: The column (x, y).
##
## Returns: The cell above the top block; z = 0 for an empty column.
static func ground_cell(grid: BlockGrid, column: Vector2i) -> Vector3i:
	# Cells outside the grid read as empty.
	var cell := Vector3i(column.x, column.y, grid.size.z)
	while cell.z > 0 and grid.get_block(cell - Block.UP) == BlockType.EMPTY:
		cell.z -= 1
	return cell
