## Block renderer: draws a BlockGrid with one MultiMesh per block type.
##
## Grid cell (x, y, z), z up, is drawn centred at
## (x, z * [constant BlockType.BLOCK_HEIGHT], y) in Godot coordinates.
class_name BlockRenderer
extends Node3D

## Offsets to the six face neighbours of a cell.
const _NEIGHBOURS: Array[Vector3i] = [
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0),
	Vector3i(0, 1, 0), Vector3i(0, -1, 0),
	Vector3i(0, 0, 1), Vector3i(0, 0, -1),
]

## Skip blocks with no open face. Faster, but the sky shows through the bevel grooves.
@export var cull_hidden := false


## Centre of a grid cell in Godot coordinates.
##
## [param cell]: The grid cell.
##
## Returns: The centre.
static func to_world(cell: Vector3i) -> Vector3:
	return grid_to_world(Vector3(cell))


## Converts a position in grid coordinates to Godot coordinates.
##
## [param position]: Position in grid coordinates.
##
## Returns: (x, z * [constant BlockType.BLOCK_HEIGHT], y).
static func grid_to_world(position: Vector3) -> Vector3:
	return Vector3(position.x, position.z * BlockType.BLOCK_HEIGHT, position.y)


## Replaces what is drawn with the contents of a grid.
##
## [param grid]: The grid to draw.
func show_grid(grid: BlockGrid) -> void:
	for child in get_children():
		child.queue_free()
	var cells_by_type := {}
	for z in grid.size.z:
		for y in grid.size.y:
			for x in grid.size.x:
				var cell := Vector3i(x, y, z)
				var type := grid.get_block(cell)
				if type != BlockType.EMPTY and (not cull_hidden or _is_exposed(grid, cell)):
					cells_by_type.get_or_add(type, []).append(cell)
	for type in cells_by_type:
		add_child(_make_layer(type, cells_by_type[type]))


## Lists the blocks currently drawn.
##
## Returns: Cell to block type for every drawn block.
func drawn_blocks() -> Dictionary:
	var blocks := {}
	for layer in get_children():
		if layer.is_queued_for_deletion() or not layer.has_meta("block_type"):
			continue
		for cell in layer.get_meta("cells"):
			blocks[cell] = layer.get_meta("block_type")
	return blocks


## Whether a cell has an empty face neighbour. Outside the grid counts as empty, except below it.
##
## [param grid]: The grid.
## [param cell]: The cell.
##
## Returns: True if any face neighbour is empty.
func _is_exposed(grid: BlockGrid, cell: Vector3i) -> bool:
	for offset in _NEIGHBOURS:
		var neighbour := cell + offset
		if neighbour.z >= 0 and grid.get_block(neighbour) == BlockType.EMPTY:
			return true
	return false


## A layer drawing cells with the mesh of a block type, with the type and cells as metadata.
##
## [param type]: The block type.
## [param cells]: Cells to draw.
##
## Returns: The new layer.
func _make_layer(type: int, cells: Array) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	# Must be set before instance_count.
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = load(BlockType.mesh_path(type))
	multimesh.instance_count = cells.size()
	for i in cells.size():
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, to_world(cells[i])))
	var layer := MultiMeshInstance3D.new()
	layer.name = BlockType.block(type).block_name
	layer.set_meta("block_type", type)
	layer.set_meta("cells", cells)
	layer.multimesh = multimesh
	return layer
