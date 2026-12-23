## Leaf block: a tree's leaves, or a bush.
##
## Grid state [constant SPREAD_STATE] is its spread. Each block tick a leaf
## with spread above 0 puts a leaf with spread - 1 into each empty face
## neighbour. A bush is a leaf with spread 0.
class_name LeafBlock
extends Block

## Grid state holding a leaf's spread.
const SPREAD_STATE := 0


## Creates the leaf block type.
func _init() -> void:
	super(BlockType.LEAF, "leaf", Color(0.18, 0.48, 0.20))


## Leaf blocks have rules.
##
## Returns: True.
func has_rules() -> bool:
	return true


## Puts a leaf into a cell.
##
## [param cell]: The cell, inside the grid.
## [param spread]: The leaf's spread.
## [param rules]: The block rules, with the grid and the water.
static func grow(cell: Vector3i, spread: int, rules: BlockRules) -> void:
	BlockType.place(rules.grid, rules.water, cell, BlockType.LEAF)
	rules.grid.set_state(cell, SPREAD_STATE, spread)


## Puts a leaf with spread - 1 into each empty face neighbour of each leaf
## with spread above 0.
##
## [param cells]: The cells holding leaves.
## [param rules]: The block rules, with the grid and the water.
##
## Returns: True if any leaf grew.
func update(cells: Array[Vector3i], rules: BlockRules) -> bool:
	var spreads := rules.grid.get_state_each(cells, SPREAD_STATE)
	var changed := false
	for i in cells.size():
		if spreads[i] <= 0:
			continue
		for offset in FACE_OFFSETS:
			var neighbour := cells[i] + offset
			if rules.grid.contains(neighbour) and rules.grid.get_block(neighbour) == BlockType.EMPTY:
				grow(neighbour, spreads[i] - 1, rules)
				changed = true
	return changed
