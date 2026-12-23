## Brown block: dirt, which turns green when the groundwater reaches it.
##
## Each block tick a brown block's groundwater level is updated as for every
## soil block; above 0 it turns green. Then every water cell touching soil
## loses [constant SoilBlock.DRAIN_UNITS].
class_name BrownBlock
extends SoilBlock


## Creates the brown block type.
func _init() -> void:
	super(BlockType.BROWN, "brown", Color(0.55, 0.37, 0.22))


## Turns each block whose groundwater level rises above 0 green, holding the
## level, then drains the water cells touching soil.
##
## [param cells]: The cells holding brown blocks.
## [param rules]: The block rules, with the grid and the water.
##
## Returns: True if any block turned green.
func update(cells: Array[Vector3i], rules: BlockRules) -> bool:
	var touching_cells := find_cells_touching_water(rules.water)
	var neighbour_levels := find_neighbour_groundwater(cells, rules.grid)
	var changed := false
	for i in cells.size():
		var cell := cells[i]
		var groundwater := next_groundwater(0, neighbour_levels[i], touching_cells.has(cell))
		if groundwater > 0:
			rules.grid.set_block(cell, BlockType.GREEN)
			rules.grid.set_state(cell, GROUNDWATER_STATE, groundwater)
			changed = true
	_drain_water_touching_soil(rules)
	return changed


## Takes [constant SoilBlock.DRAIN_UNITS] from every water cell with a brown
## or green face neighbour.
##
## [param rules]: The block rules, with the grid and the water.
func _drain_water_touching_soil(rules: BlockRules) -> void:
	var wet_cells := rules.water.visible_cells()
	var brown_counts := rules.grid.count_neighbours_each(wet_cells, BlockType.BROWN, BlockGrid.FACE_NEIGHBOURS)
	var green_counts := rules.grid.count_neighbours_each(wet_cells, BlockType.GREEN, BlockGrid.FACE_NEIGHBOURS)
	for i in wet_cells.size():
		if brown_counts[i] + green_counts[i] > 0:
			rules.water.take(wet_cells[i], DRAIN_UNITS)
