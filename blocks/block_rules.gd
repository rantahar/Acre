## Block rules: runs the rules of every block type on a grid.
##
## Each update first finds the blocks of every type with rules, then lets each
## type update all its blocks, so a block changed in this update is not updated
## again by its new type. Data about a block lives on the grid.
class_name BlockRules
extends RefCounted

## The block grid.
var grid: BlockGrid
## The water of the grid.
var water: Water


## Creates the rules for a grid.
##
## [param block_grid]: The block grid.
## [param grid_water]: The water of the grid.
func _init(block_grid: BlockGrid, grid_water: Water) -> void:
	grid = block_grid
	water = grid_water


## Runs one block tick: every type with rules updates all its blocks.
##
## Returns: True if any block changed.
func update() -> bool:
	var cells_by_type := {}
	for type in BlockType.drawable_types():
		if BlockType.block(type).has_rules():
			cells_by_type[type] = grid.find_blocks(type)
	var changed := false
	for type in cells_by_type:
		var cells: Array[Vector3i] = []
		cells.assign(cells_by_type[type])
		changed = BlockType.block(type).update(cells, self) or changed
	return changed
