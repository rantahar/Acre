## Water renderer: draws a water block in every cell holding at least
## Water.VISIBLE_AMOUNT units (one unit).
##
## Source cells are skipped, since the source block is drawn there.
class_name WaterRenderer
extends Node3D

var _layer: MultiMeshInstance3D


## Redraws from the current water amounts.
func show_water(water: Water, grid: BlockGrid) -> void:
	if _layer == null:
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = load(BlockType.mesh_path(BlockType.BLUE))
		_layer = MultiMeshInstance3D.new()
		_layer.name = "water"
		_layer.multimesh = multimesh
		add_child(_layer)
	var cells := water.visible_cells().filter(
		func(cell: Vector3i) -> bool: return grid.get_block(cell) != BlockType.SOURCE
	)
	var multimesh := _layer.multimesh
	if multimesh.instance_count < cells.size():
		multimesh.instance_count = maxi(cells.size(), multimesh.instance_count * 2)
	multimesh.visible_instance_count = cells.size()
	for i in cells.size():
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, BlockRenderer.to_world(cells[i])))
