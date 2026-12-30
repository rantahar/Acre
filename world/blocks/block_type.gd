## Block types: the kinds of block, their saved meshes, and placing a block.
##
## A block type is a small integer stored in the grid. Each drawable type has
## a class in world/blocks/types/ with its name, colour and rules, and a mesh file
## made by block_generator/generate_block_meshes.gd.
class_name BlockType
extends RefCounted

## Block types: no block, vegetation, water, dirt, rock, water source, basic
## concrete, water bundle (water bound for watering soil), leaf (also a
## bush), wood (a tree's trunk and branch).
enum { EMPTY, GREEN, BLUE, BROWN, GRAY, SOURCE, WHITE, WATER_BUNDLE, LEAF, WOOD }

## Folder holding one generated mesh per drawable block type.
const _MESH_DIR := "res://assets/blocks"

## Height of a block relative to its width.
const BLOCK_HEIGHT := 1.2

## Class of each drawable type.
const _BLOCK_SCRIPTS := {
	GREEN: preload("res://world/blocks/types/green.gd"),
	BLUE: preload("res://world/blocks/types/blue.gd"),
	BROWN: preload("res://world/blocks/types/brown.gd"),
	GRAY: preload("res://world/blocks/types/gray.gd"),
	SOURCE: preload("res://world/blocks/types/source.gd"),
	WHITE: preload("res://world/blocks/types/white.gd"),
	WATER_BUNDLE: preload("res://world/blocks/types/water_bundle.gd"),
	LEAF: preload("res://world/blocks/types/leaf.gd"),
	WOOD: preload("res://world/blocks/types/wood.gd"),
}

## The one Block of each drawable type, made on first use.
static var _blocks := {}


## The drawable block types.
##
## Returns: Every type except [constant EMPTY].
static func drawable_types() -> Array:
	return _BLOCK_SCRIPTS.keys()


## The Block of a drawable type: its name, colour and rules.
##
## [param type]: A drawable block type.
##
## Returns: The type's Block.
static func block(type: int) -> Block:
	if not _blocks.has(type):
		_blocks[type] = _BLOCK_SCRIPTS[type].new()
	return _blocks[type]


## Path of the saved mesh for a block type.
##
## [param type]: A drawable block type.
##
## Returns: Path of the .res file.
static func mesh_path(type: int) -> String:
	return "%s/%s.res" % [_MESH_DIR, block(type).block_name]


## Puts a block into a cell, moving the water there and the water column above
## it up by one cell (see [method Water.displace_up]).
##
## [param grid]: The block grid.
## [param water]: The water of the grid.
## [param cell]: The cell, inside the grid.
## [param type]: The block type to put there.
##
## Returns: Units of water lost because there was no room above.
static func place(grid: BlockGrid, water: Water, cell: Vector3i, type: int) -> float:
	var lost_units := water.displace_up(cell)
	grid.set_block(cell, type)
	return lost_units
