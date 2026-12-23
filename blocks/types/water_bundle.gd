## Water bundle: water a steward binds into a block to water the soil.
##
## It holds [constant WATER_UNITS] of water. At the next block tick it is
## gone: on soil it soaks in all at once, watering the soil for
## [constant SoilBlock.WATERING_TICKS] ticks; anywhere else it becomes loose
## water in its cell.
class_name WaterBundleBlock
extends Block

## Units of water in a water bundle.
const WATER_UNITS := 1.0


## Creates the water bundle block type.
func _init() -> void:
	super(BlockType.WATER_BUNDLE, "water_bundle", Color(0.30, 0.45, 0.80))


## Water bundles have rules.
##
## Returns: True.
func has_rules() -> bool:
	return true


## Soaks each bundle into the soil below it, or turns it into water.
##
## [param cells]: The cells holding water bundles.
## [param rules]: The block rules, with the grid and the water.
##
## Returns: True if there were any water bundles.
func update(cells: Array[Vector3i], rules: BlockRules) -> bool:
	for cell in cells:
		var below := cell - Vector3i(0, 0, 1)
		rules.grid.set_block(cell, BlockType.EMPTY)
		var below_type := rules.grid.get_block(below)
		if below_type == BlockType.BROWN or below_type == BlockType.GREEN:
			rules.grid.set_state(below, SoilBlock.WATERING_STATE, SoilBlock.WATERING_TICKS)
		else:
			rules.water.add(cell, WATER_UNITS)
	return not cells.is_empty()
