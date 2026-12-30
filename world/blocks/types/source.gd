## Source block: water appears in its cell, up to a set pressure.
class_name SourceBlock
extends Block


## Creates the source block type.
func _init() -> void:
	super(BlockType.SOURCE, "source", Color(0.45, 0.85, 0.95))
