## White block: basic concrete, the steward's building block.
##
## The supply area is a platform of white blocks marked with
## [constant SUPPLY_STATE]. Each of them makes a loose white block on top of
## itself, again [constant SUPPLY_TICKS] ticks after the last one was taken.
## Other white blocks do nothing.
class_name WhiteBlock
extends Block

## State index: 1 for a block of the supply platform, else 0.
const SUPPLY_STATE := 0
## State index: block ticks a supply block still waits before it makes the
## next block.
const WAIT_STATE := 1
## Block ticks a supply block waits once the cell above it is empty.
const SUPPLY_TICKS := 5


## Creates the white block type.
func _init() -> void:
	super(BlockType.WHITE, "white", Color(0.92, 0.92, 0.90))


## Makes a white block part of the supply platform.
##
## [param grid]: The block grid.
## [param cell]: The cell of the white block.
static func mark_supply(grid: BlockGrid, cell: Vector3i) -> void:
	grid.set_state(cell, SUPPLY_STATE, 1)


## White blocks have rules.
##
## Returns: True.
func has_rules() -> bool:
	return true


## Makes a loose white block on each supply block whose wait is over.
##
## [param cells]: The cells holding white blocks.
## [param rules]: The block rules, with the grid and the water.
##
## Returns: True if any block was made.
func update(cells: Array[Vector3i], rules: BlockRules) -> bool:
	var grid := rules.grid
	var changed := false
	for cell in cells:
		if grid.get_state(cell, SUPPLY_STATE) == 0:
			continue
		var above := cell + UP
		var wait_ticks := grid.get_state(cell, WAIT_STATE)
		if not grid.contains(above) or grid.get_block(above) != BlockType.EMPTY:
			grid.set_state(cell, WAIT_STATE, SUPPLY_TICKS)
		elif wait_ticks > 0:
			grid.set_state(cell, WAIT_STATE, wait_ticks - 1)
		else:
			BlockType.place(grid, rules.water, above, BlockType.WHITE)
			grid.set_loose(above, true)
			grid.set_state(cell, WAIT_STATE, SUPPLY_TICKS)
			changed = true
	return changed
