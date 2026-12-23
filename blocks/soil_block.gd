## Soil block: dirt or vegetation, holding its groundwater level and watering
## in its grid states.
##
## The groundwater level spreads from water, at most one block per block
## tick. Each tick a soil block's level becomes the highest of: its own - 1;
## its highest green side neighbour's - 1 and its green neighbour below's - 1,
## as moving sideways or up loses 1; its green neighbour above's, as moving
## down loses nothing; and [constant RIVERSIDE_GROUNDWATER] if a face
## neighbour holds visible water. A watered block (watering state above 0,
## set by a water bundle soaking in) has at least
## [constant WATERED_GROUNDWATER]; its watering falls by 1 per tick. A soil
## block with a level above 0 is green. The water it touches is not used up.
class_name SoilBlock
extends Block

## Grid state holding a soil block's groundwater level.
const GROUNDWATER_STATE := 0
## Grid state holding the block ticks a soil block stays watered.
const WATERING_STATE := 1
## Groundwater level of a soil block touching water.
const RIVERSIDE_GROUNDWATER := 9
## Groundwater level of a watered soil block.
const WATERED_GROUNDWATER := 2
## Block ticks a water bundle keeps the soil watered.
const WATERING_TICKS := 60


## Soil blocks have rules.
##
## Returns: True.
func has_rules() -> bool:
	return true


## Computes the groundwater levels the green neighbours of many cells give:
## the highest of the side neighbours' - 1, the one below's - 1, and the one
## above's.
##
## [param cells]: The cells.
## [param grid]: The block grid.
##
## Returns: One level per cell, in the order of [param cells]; at most 0
## where no green neighbour gives more.
func find_neighbour_groundwater(cells: Array[Vector3i], grid: BlockGrid) -> PackedInt32Array:
	var side_levels := grid.max_neighbour_state_each(cells, BlockType.GREEN, GROUNDWATER_STATE, BlockGrid.SIDE_NEIGHBOURS)
	var above_levels := grid.max_neighbour_state_each(cells, BlockType.GREEN, GROUNDWATER_STATE, BlockGrid.ABOVE_NEIGHBOUR)
	var below_levels := grid.max_neighbour_state_each(cells, BlockType.GREEN, GROUNDWATER_STATE, BlockGrid.BELOW_NEIGHBOUR)
	var neighbour_levels := PackedInt32Array()
	neighbour_levels.resize(cells.size())
	for i in cells.size():
		neighbour_levels[i] = maxi(maxi(side_levels[i], below_levels[i]) - 1, above_levels[i])
	return neighbour_levels


## Computes a soil block's groundwater level for the next block tick.
##
## [param groundwater]: Its level now.
## [param neighbour_groundwater]: The level its green neighbours give.
## [param is_touching_water]: Whether a face neighbour holds visible water.
## [param is_watered]: Whether the block is watered.
##
## Returns: The highest of [param groundwater] - 1, [param neighbour_groundwater],
## [constant RIVERSIDE_GROUNDWATER] when touching water and
## [constant WATERED_GROUNDWATER] when watered.
func next_groundwater(groundwater: int, neighbour_groundwater: int, is_touching_water: bool, is_watered: bool) -> int:
	var level := maxi(groundwater - 1, neighbour_groundwater)
	if is_touching_water:
		level = maxi(level, RIVERSIDE_GROUNDWATER)
	if is_watered:
		level = maxi(level, WATERED_GROUNDWATER)
	return level


## Finds the cells that touch visible water through a face.
##
## [param water]: The water.
##
## Returns: Those cells, as keys.
func find_cells_touching_water(water: Water) -> Dictionary:
	var touching_cells := {}
	for wet_cell in water.visible_cells():
		for offset in FACE_OFFSETS:
			touching_cells[wet_cell + offset] = true
	return touching_cells
