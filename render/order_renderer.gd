## Order renderer: draws the orders on a BlockGrid as see-through boxes.
##
## A remove order is a red box a little larger than its block; a build order
## is a box in the wanted block type's colour in its empty cell. It only
## reads the grid.
class_name OrderRenderer
extends MultiMeshInstance3D

## Colour of a remove order's box.
const REMOVE_COLOR := Color(0.9, 0.15, 0.1, 0.45)
## Opacity of a build order's box.
const BUILD_ALPHA := 0.45
## Size of a box relative to a block, a little larger so it shows around a
## block to remove.
const BOX_SCALE := 1.06


## Sets up the box mesh and its see-through material.
func _init() -> void:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var box := BoxMesh.new()
	box.size = Vector3(1.0, BlockType.BLOCK_HEIGHT, 1.0) * BOX_SCALE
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
		multimesh.set_instance_transform(i, Transform3D(Basis(), BlockRenderer.to_world(cell)))
		var color := REMOVE_COLOR
		if grid.get_order(cell) == BlockGrid.ORDER_BUILD:
			color = BlockType.block(grid.get_order_type(cell)).color
			color.a = BUILD_ALPHA
		multimesh.set_instance_color(i, color)
