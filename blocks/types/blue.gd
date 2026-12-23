## Blue block: a block of water, carried by a steward or falling as rain.
class_name BlueBlock
extends Block


## Creates the blue block type.
func _init() -> void:
	super(BlockType.BLUE, "blue", Color(0.25, 0.52, 0.90))
