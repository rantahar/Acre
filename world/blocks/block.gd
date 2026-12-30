## Block: one kind of block, its look and its rules.
##
## Each block type is a subclass in world/blocks/types/. A type's rules update all
## its blocks at once, once per block tick.
class_name Block
extends RefCounted

## Offsets to the six face neighbours of a cell.
const FACE_OFFSETS: Array[Vector3i] = [
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0),
	Vector3i(0, 1, 0), Vector3i(0, -1, 0),
	Vector3i(0, 0, 1), Vector3i(0, 0, -1),
]
## Offsets to the four side neighbours of a cell, on its own layer.
const SIDE_OFFSETS: Array[Vector3i] = [
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0),
	Vector3i(0, 1, 0), Vector3i(0, -1, 0),
]
## Offset to the cell above.
const UP := Vector3i(0, 0, 1)

## Block type, a BlockType value.
var type: int
## Name, also the name of its mesh file.
var block_name: String
## Colour.
var color: Color


## Creates a block type.
##
## [param block_type]: Block type, a BlockType value.
## [param type_name]: Name, also the name of its mesh file.
## [param block_color]: Colour.
func _init(block_type: int, type_name: String, block_color: Color) -> void:
	type = block_type
	block_name = type_name
	color = block_color


## Whether the type has rules; [method update] is called only for types that do.
##
## Returns: True if it has rules.
func has_rules() -> bool:
	return false


## Applies the type's rules to all its blocks.
##
## [param cells]: The cells holding blocks of this type.
## [param rules]: The block rules, with the grid and the water.
##
## Returns: True if any block changed.
func update(cells: Array[Vector3i], rules: BlockRules) -> bool:
	return false
