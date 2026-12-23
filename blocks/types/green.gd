## Green block: vegetation where the groundwater is high enough.
##
## Each block tick a green block's groundwater level is updated as for every
## soil block; at 0 or below it turns brown.
class_name GreenBlock
extends SoilBlock


## Creates the green block type.
func _init() -> void:
	super(BlockType.GREEN, "green", Color(0.36, 0.72, 0.30))


## Updates each block's groundwater level; a block left at 0 or below turns
## brown.
##
## [param cells]: The cells holding green blocks.
## [param rules]: The block rules, with the grid and the water.
##
## Returns: True if any block turned brown.
func update(cells: Array[Vector3i], rules: BlockRules) -> bool:
	var touching_cells := find_cells_touching_water(rules.water)
	var neighbour_levels := find_neighbour_groundwater(cells, rules.grid)
	var changed := false
	for i in cells.size():
		var cell := cells[i]
		var groundwater := next_groundwater(rules.grid.get_state(cell, GROUNDWATER_STATE), neighbour_levels[i], touching_cells.has(cell))
		if groundwater > 0:
			rules.grid.set_state(cell, GROUNDWATER_STATE, groundwater)
		else:
			rules.grid.set_block(cell, BlockType.BROWN)
			changed = true
	return changed
