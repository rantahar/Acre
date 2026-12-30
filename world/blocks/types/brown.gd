## Brown block: dirt, which turns green when the groundwater reaches it.
##
## Each block tick a brown block's groundwater level is updated as for every
## soil block; above 0 it turns green.
class_name BrownBlock
extends SoilBlock


## Creates the brown block type.
func _init() -> void:
	super(BlockType.BROWN, "brown", Color(0.55, 0.37, 0.22))


## Turns each block whose groundwater level rises above 0 green, holding the
## level.
##
## [param cells]: The cells holding brown blocks.
## [param rules]: The block rules, with the grid and the water.
##
## Returns: True if any block turned green.
func update(cells: Array[Vector3i], rules: BlockRules) -> bool:
	var touching_counts := rules.grid.count_water_neighbours_each(cells, BlockGrid.FACE_NEIGHBOURS)
	var neighbour_levels := _find_neighbour_groundwater(cells, rules.grid)
	var waterings := rules.grid.get_state_each(cells, WATERING_STATE)
	var changed := false
	for i in cells.size():
		var cell := cells[i]
		var groundwater := _next_groundwater(0, neighbour_levels[i], touching_counts[i] > 0, waterings[i] > 0)
		if groundwater > 0:
			rules.grid.set_block(cell, BlockType.GREEN)
			rules.grid.set_state(cell, GROUNDWATER_STATE, groundwater)
			if waterings[i] > 0:
				rules.grid.set_state(cell, WATERING_STATE, waterings[i] - 1)
			changed = true
	return changed
