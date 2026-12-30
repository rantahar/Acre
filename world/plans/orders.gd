## Orders: what every plan shares about the orders it puts on the grid.
##
## A plan is a set of orders ([method BlockGrid.set_order]): remove a block, or
## build a block of a type in an empty cell. The UI and the stewards both give
## orders; stewards carry them out ([OrderJob]).
class_name Orders
extends RefCounted

## Priority of orders the player gives.
const PLAYER_PRIORITY := 0
## Priority of automatic orders, lower than any player order.
const AUTOMATIC_PRIORITY := -1


## Lists the block types a build order can use now: those with a loose block
## on the map, water bundles left out.
##
## [param grid]: The block grid.
##
## Returns: The block types.
static func available_types(grid: BlockGrid) -> Array[int]:
	var types: Array[int] = []
	for type in BlockType.drawable_types():
		if type != BlockType.WATER_BUNDLE and not grid.find_loose_blocks(PackedByteArray([type])).is_empty():
			types.append(type)
	return types
