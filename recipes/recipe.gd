## Recipe: a set of blocks ordered with one click.
##
## A recipe only says which blocks go where; what they do once built is up to
## the block rules. Each kind of recipe is a subclass that fills
## [member blocks] in its constructor.
class_name Recipe
extends RefCounted

## Name shown in the menu.
var recipe_name: String
## Offset from the cell the recipe is placed in to block type. The front faces
## -y, and the lowest layer is at z = 0.
var blocks: Dictionary[Vector3i, int] = {}


## Lists the recipes the player can place.
##
## Returns: The recipes, in menu order.
static func all() -> Array[Recipe]:
	return [HouseRecipe.basic(), HouseRecipe.good(), TreeRecipe.new()]


## Finds how to turn a recipe so its front faces a column.
##
## [param from]: Cell the recipe is placed in.
## [param toward]: Cell to face.
##
## Returns: Quarter turns, for [method placed_at].
static func turns_toward(from: Vector3i, toward: Vector3i) -> int:
	var offset := toward - from
	if absi(offset.x) > absi(offset.y):
		return 1 if offset.x > 0 else 3
	return 2 if offset.y > 0 else 0


## Lists the recipe's blocks as cells on the map.
##
## [param cell]: The cell the recipe is placed in.
## [param quarter_turns]: Quarter turns around the vertical axis; the front
## faces -y, +x, +y and -x for 0 to 3.
##
## Returns: Cell to block type; cells may be outside the grid.
func placed_at(cell: Vector3i, quarter_turns: int) -> Dictionary[Vector3i, int]:
	var placed_blocks: Dictionary[Vector3i, int] = {}
	for offset in blocks:
		var turned_offset := offset
		for turn in quarter_turns:
			turned_offset = Vector3i(-turned_offset.y, turned_offset.x, turned_offset.z)
		placed_blocks[cell + turned_offset] = blocks[offset]
	return placed_blocks


## Orders the recipe built. Cells outside the grid or holding a block are left
## as they are.
##
## [param grid]: The block grid.
## [param placed_blocks]: Cell to block type, from [method placed_at].
## [param priority]: Priority of the orders.
static func order(grid: BlockGrid, placed_blocks: Dictionary[Vector3i, int], priority: int) -> void:
	for cell in placed_blocks:
		if grid.contains(cell) and grid.get_block(cell) == BlockType.EMPTY:
			grid.set_order(cell, BlockGrid.ORDER_BUILD, placed_blocks[cell], priority)
