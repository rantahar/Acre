## Order renderer: draws the orders on a BlockGrid as see-through boxes.
##
## A remove order is a red box a little larger than its block; a build order
## is a box in the wanted block type's colour in its empty cell. A second
## instance previews a drag with [method show_preview]. It only reads the grid.
class_name OrderRenderer
extends MultiMeshInstance3D

## Colour of a remove order's box.
const _REMOVE_COLOR := Color(0.9, 0.15, 0.1, 0.45)
## Colour of the preview of deleting orders.
const _CLEAR_COLOR := Color(1.0, 1.0, 1.0, 0.45)
## Opacity of a build order's box.
const _BUILD_ALPHA := 0.45
## Size of a box relative to a block, a little larger so it shows around a
## block to remove.
const _BOX_SCALE := 1.06


## Sets up the box mesh and its see-through material.
func _init() -> void:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var box := BoxMesh.new()
	box.size = Vector3(1.0, BlockType.BLOCK_HEIGHT, 1.0) * _BOX_SCALE
	box.material = material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = box


## Replaces what is drawn with the orders on a grid.
##
## [param grid]: The grid whose orders to draw.
func show_orders(grid: BlockGrid) -> void:
	var cells := grid.find_orders()
	multimesh.instance_count = cells.size()
	for i in cells.size():
		var cell: Vector3i = cells[i]
		_set_box(i, cell, _box_color(grid.get_order(cell), grid.get_order_type(cell)))


## Replaces what is drawn with boxes for one order, as a preview of it.
##
## [param cells]: The cells to draw boxes in.
## [param order]: The order; [constant BlockGrid.ORDER_NONE] for deleting orders.
## [param type]: Block type of a build order.
func show_preview(cells: Array[Vector3i], order: int, type: int) -> void:
	multimesh.instance_count = cells.size()
	for i in cells.size():
		_set_box(i, cells[i], _box_color(order, type))


## Colour of an order's box.
##
## [param order]: The order.
## [param type]: Block type of a build order.
##
## Returns: The colour, see-through.
func _box_color(order: int, type: int) -> Color:
	match order:
		BlockGrid.ORDER_REMOVE:
			return _REMOVE_COLOR
		BlockGrid.ORDER_BUILD:
			return Color(BlockType.block(type).color, _BUILD_ALPHA)
	return _CLEAR_COLOR


## Places and colours one box.
##
## [param index]: Index of the box.
## [param cell]: The cell it is drawn in.
## [param color]: Its colour.
func _set_box(index: int, cell: Vector3i, color: Color) -> void:
	multimesh.set_instance_transform(index, Transform3D(Basis(), CellSpace.to_world(cell)))
	multimesh.set_instance_color(index, color)
