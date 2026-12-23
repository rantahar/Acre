## Soil block: dirt or vegetation, holding the groundwater level in its grid
## state.
##
## The groundwater level spreads from water, at most one block per block
## tick. Each tick a soil block's level becomes the highest of: its own - 1;
## its highest green side neighbour's - 1 and its green neighbour below's - 1,
## as moving sideways or up loses 1; its green neighbour above's, as moving
## down loses nothing; and [constant RIVERSIDE_GROUNDWATER] if a face
## neighbour holds visible water. A soil block with a level above 0 is green.
## Each block tick every water cell touching soil loses [constant DRAIN_UNITS].
class_name SoilBlock
extends Block

## Grid state holding a soil block's groundwater level.
const GROUNDWATER_STATE := 0
## Groundwater level of a soil block touching water.
const RIVERSIDE_GROUNDWATER := 9
## Units a water cell touching soil loses per block tick.
const DRAIN_UNITS := 1.0
## Offsets to the six face neighbours of a cell.
const NEIGHBOURS: Array[Vector3i] = [
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0),
	Vector3i(0, 1, 0), Vector3i(0, -1, 0),
	Vector3i(0, 0, 1), Vector3i(0, 0, -1),
]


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
##
## Returns: The highest of [param groundwater] - 1, [param neighbour_groundwater]
## and, when touching water, [constant RIVERSIDE_GROUNDWATER].
func next_groundwater(groundwater: int, neighbour_groundwater: int, is_touching_water: bool) -> int:
	var level := maxi(groundwater - 1, neighbour_groundwater)
	return maxi(level, RIVERSIDE_GROUNDWATER) if is_touching_water else level


## Finds the cells that touch visible water through a face.
##
## [param water]: The water.
##
## Returns: Those cells, as keys.
func find_cells_touching_water(water: Water) -> Dictionary:
	var touching_cells := {}
	for wet_cell in water.visible_cells():
		for offset in NEIGHBOURS:
			touching_cells[wet_cell + offset] = true
	return touching_cells
