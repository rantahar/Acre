## White block: basic concrete, the steward's building block.
class_name WhiteBlock
extends Block


## Creates the white block type.
func _init() -> void:
	super(BlockType.WHITE, "white", Color(0.92, 0.92, 0.90))
