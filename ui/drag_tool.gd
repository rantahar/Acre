## Drag tool: build and remove orders given by dragging a shape.
##
## Pressing starts a drag ([OrderDrag]), moving stretches it to the block pointed
## at and releasing gives the orders. For a box the drag marks the level base;
## after the release moving the mouse up or down sets the height or depth, and
## another press gives the orders.
## Building starts in the empty cell on the face under the pointer, of a block or
## of a build order, so orders can be stacked. Removing orders blocks removed;
## started on an order it deletes the orders in the shape instead.
## Orders get priority [constant Orders.PLAYER_PRIORITY].
class_name DragTool
extends RefCounted

## Emitted after an order was added or cleared.
signal orders_changed
## Emitted when the cells a drag would change have changed.
##
## [param cells]: The cells; empty when there is nothing to show.
## [param order]: The order they would get; [constant BlockGrid.ORDER_NONE] when
## orders are deleted.
## [param type]: Block type of a build order.
signal preview_changed(cells: Array[Vector3i], order: int, type: int)

## Whether drags remove blocks instead of building them.
var is_removing := false
## Block type to build.
var build_type := BlockType.WHITE
## Shape a drag makes, a [enum Shapes.Kind].
var shape := Shapes.Kind.AREA

var _grid: BlockGrid
var _camera: Camera3D
## The drag going on, or null.
var _drag: OrderDrag
## Whether the drag's base is done and the mouse now sets its height.
var _is_raising := false
## Level the mouse pointed at beside the box when its base was done.
var _raise_start := 0.0
## Whether the drag deletes orders instead of giving them.
var _is_clearing := false


## Creates the tool.
##
## [param grid]: The block grid.
## [param camera]: The camera the drags are seen through.
func _init(grid: BlockGrid, camera: Camera3D) -> void:
	_grid = grid
	_camera = camera


## Whether a drag is going on.
##
## Returns: True from the press until the orders are given.
func is_dragging() -> bool:
	return _drag != null


## Starts a drag, or gives the orders of a box whose height is set.
##
## [param screen_point]: The pointer, in viewport pixels.
func press(screen_point: Vector2) -> void:
	if _is_raising:
		_give_orders(_changed_cells())
		cancel()
	else:
		_start_drag(screen_point)


## Stretches the drag, or sets the height of a box whose base is done.
##
## [param screen_point]: The pointer, in viewport pixels.
func move(screen_point: Vector2) -> void:
	if _is_raising:
		_raise_drag(screen_point)
	elif _drag != null:
		_stretch_drag(screen_point)


## Finishes a drag: gives its orders, or for a box goes on to its height.
##
## [param screen_point]: The pointer, in viewport pixels.
func release(screen_point: Vector2) -> void:
	_stretch_drag(screen_point)
	if Shapes.is_box(shape):
		_is_raising = true
		_raise_start = _pointed_level(screen_point)
	else:
		_give_orders(_changed_cells())
		cancel()


## Ends the drag and its preview, if there is one.
func cancel() -> void:
	if _drag == null:
		return
	_drag = null
	_is_raising = false
	var no_cells: Array[Vector3i] = []
	preview_changed.emit(no_cells, BlockGrid.ORDER_NONE, BlockType.EMPTY)


## Starts a drag at the cell under the pointer, if there is one to order in.
##
## [param screen_point]: The pointer, in viewport pixels.
func _start_drag(screen_point: Vector2) -> void:
	var start := CellPicker.pick_order_cell(_grid, _camera, screen_point, is_removing)
	if start == CellPicker.NO_CELL:
		return
	_is_clearing = is_removing and _has_order(start)
	_drag = OrderDrag.new(start)
	_show_preview()


## Stretches the drag to the cell under the pointer; it stays as it is while
## the pointer is on none.
##
## [param screen_point]: The pointer, in viewport pixels.
func _stretch_drag(screen_point: Vector2) -> void:
	var pointed_cell := CellPicker.pick_order_cell(_grid, _camera, screen_point, is_removing)
	if pointed_cell != CellPicker.NO_CELL and _drag.stretch_to(pointed_cell, Shapes.is_box(shape)):
		_show_preview()


## Sets the box's height from how far the mouse has moved up or down since its
## base was done, within the grid.
##
## [param screen_point]: The pointer, in viewport pixels.
func _raise_drag(screen_point: Vector2) -> void:
	var base_level := _drag.start_cell.z
	var height := clampi(roundi(_pointed_level(screen_point) - _raise_start), -base_level, _grid.size.z - 1 - base_level)
	if height != _drag.height:
		_drag.height = height
		_show_preview()


## Finds the level the mouse points at on an upright plane through the drag's
## end cell, facing the camera.
##
## [param screen_point]: The pointer, in viewport pixels.
##
## Returns: The level, in blocks; the drag's own while it points past the plane.
func _pointed_level(screen_point: Vector2) -> float:
	var facing := _camera.global_basis.z
	facing.y = 0.0
	var plane := Plane(facing.normalized(), CellSpace.to_world(_drag.end_cell))
	var point: Variant = plane.intersects_ray(_camera.project_ray_origin(screen_point), _camera.project_ray_normal(screen_point))
	return point.y / BlockType.BLOCK_HEIGHT if point != null else float(_drag.start_cell.z + _drag.height)


## Whether a cell has an order.
##
## [param cell]: The cell.
##
## Returns: True if it has one.
func _has_order(cell: Vector3i) -> bool:
	return _grid.get_order(cell) != BlockGrid.ORDER_NONE


## Lists the cells of the drag that its orders apply to: orders when
## deleting, blocks when removing, empty cells when building.
##
## Returns: The cells.
func _changed_cells() -> Array[Vector3i]:
	return Shapes.cells(_drag, shape).filter(func(cell: Vector3i) -> bool:
		if not _grid.contains(cell):
			return false
		if _is_clearing:
			return _has_order(cell)
		return (_grid.get_block(cell) != BlockType.EMPTY) == is_removing)


## Emits the cells the drag would change now and the order they would get.
func _show_preview() -> void:
	preview_changed.emit(_changed_cells(), _order(), build_type)


## The order the drag gives.
##
## Returns: Remove or build, or [constant BlockGrid.ORDER_NONE] when it deletes
## orders.
func _order() -> int:
	if _is_clearing:
		return BlockGrid.ORDER_NONE
	return BlockGrid.ORDER_REMOVE if is_removing else BlockGrid.ORDER_BUILD


## Gives the drag's order to cells, or deletes their orders.
##
## [param cells]: The cells, from [method _changed_cells].
func _give_orders(cells: Array[Vector3i]) -> void:
	var order := _order()
	for cell in cells:
		_grid.set_order(cell, order, build_type, Orders.PLAYER_PRIORITY)
	orders_changed.emit()
