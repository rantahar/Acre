## Green block: vegetation where the groundwater is high enough.
##
## Each block tick a green block's groundwater level is updated as for every
## soil block; at 0 or below it turns brown. A green block with an empty cell
## above, holding no visible water, grows a bush there if at least
## [constant BUSH_WATER_NEIGHBOURS] of its 26 neighbours hold visible water, at
## least [constant BUSH_GREEN_NEIGHBOURS] are green and none is a leaf. It
## plants a small tree there if it is the middle of a plus sign of green blocks
## (all four side neighbours are green), its level is
## [constant TREE_GROUNDWATER] and no green neighbour's is higher: a watered
## spot, not the band along the river.
class_name GreenBlock
extends SoilBlock

## Least neighbours holding visible water for a bush, out of 26.
const BUSH_WATER_NEIGHBOURS := 3
## Least green neighbours for a bush, out of 26.
const BUSH_GREEN_NEIGHBOURS := 9
## Groundwater level of a green block that plants a tree, if no green
## neighbour's is higher.
const TREE_GROUNDWATER := 2


## Creates the green block type.
func _init() -> void:
	super(BlockType.GREEN, "green", Color(0.36, 0.72, 0.30))


## Updates each block's groundwater level; a block left at 0 or below turns
## brown, and the others may grow a bush or plant a tree.
##
## [param cells]: The cells holding green blocks.
## [param rules]: The block rules, with the grid and the water.
##
## Returns: True if any block turned brown or grew a plant.
func update(cells: Array[Vector3i], rules: BlockRules) -> bool:
	var touching_counts := rules.grid.count_water_neighbours_each(cells, BlockGrid.FACE_NEIGHBOURS)
	var neighbour_levels := _find_neighbour_groundwater(cells, rules.grid)
	var groundwater_levels := rules.grid.get_state_each(cells, GROUNDWATER_STATE)
	var waterings := rules.grid.get_state_each(cells, WATERING_STATE)
	var changed := false
	for i in cells.size():
		var cell := cells[i]
		var groundwater := _next_groundwater(groundwater_levels[i], neighbour_levels[i], touching_counts[i] > 0, waterings[i] > 0)
		if groundwater > 0:
			rules.grid.set_state(cell, GROUNDWATER_STATE, groundwater)
			if waterings[i] > 0:
				rules.grid.set_state(cell, WATERING_STATE, waterings[i] - 1)
		else:
			rules.grid.set_block(cell, BlockType.BROWN)
			changed = true
	return _grow_plants(cells, rules) or changed


## Grows a bush or plants a tree on the green blocks that qualify.
##
## [param cells]: The cells that held green blocks at the start of the update.
## [param rules]: The block rules, with the grid and the water.
##
## Returns: True if any plant grew.
func _grow_plants(cells: Array[Vector3i], rules: BlockRules) -> bool:
	var grid := rules.grid
	var open_counts := grid.count_neighbours_each(cells, BlockType.EMPTY, BlockGrid.ABOVE_NEIGHBOUR)
	var green_counts := grid.count_neighbours_each(cells, BlockType.GREEN, BlockGrid.ALL_NEIGHBOURS)
	var side_green_counts := grid.count_neighbours_each(cells, BlockType.GREEN, BlockGrid.SIDE_NEIGHBOURS)
	var highest_levels := grid.max_neighbour_state_each(cells, BlockType.GREEN, GROUNDWATER_STATE, BlockGrid.ALL_NEIGHBOURS)
	var water_counts := grid.count_water_neighbours_each(cells, BlockGrid.ALL_NEIGHBOURS)
	var changed := false
	for i in cells.size():
		var cell := cells[i]
		if open_counts[i] == 0 or grid.get_block(cell) != BlockType.GREEN or rules.water.is_visible(cell + UP):
			continue
		var is_bush_spot: bool = water_counts[i] >= BUSH_WATER_NEIGHBOURS \
			and green_counts[i] >= BUSH_GREEN_NEIGHBOURS \
			and grid.count_neighbours(cell, BlockType.LEAF, BlockGrid.ALL_NEIGHBOURS) == 0
		if is_bush_spot:
			LeafBlock.grow(cell + UP, 0, rules)
			changed = true
		elif side_green_counts[i] == SIDE_OFFSETS.size() \
				and grid.get_state(cell, GROUNDWATER_STATE) == TREE_GROUNDWATER and highest_levels[i] <= TREE_GROUNDWATER:
			WoodBlock.plant(cell + UP, rules)
			changed = true
	return changed

