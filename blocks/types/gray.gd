## Gray block: rock.
class_name GrayBlock
extends Block


## Creates the gray block type.
func _init() -> void:
	super(BlockType.GRAY, "gray", Color(0.56, 0.57, 0.60))
