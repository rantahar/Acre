## Block types: the kinds of block, their colours and saved meshes.
##
## A block type is a small integer stored in the grid. Each drawable type has
## a name, a colour and a mesh file made by tools/generate_block_meshes.gd.
class_name BlockType
extends RefCounted

## Block types: no block, vegetation, water, dirt, rock, water source, basic
## concrete.
enum { EMPTY, GREEN, BLUE, BROWN, GRAY, SOURCE, WHITE }

## Folder holding one generated mesh per drawable block type.
const MESH_DIR := "res://assets/blocks"

## Height of a block relative to its width.
const BLOCK_HEIGHT := 1.2

## Name of each drawable type, also its mesh file name.
const NAMES := {
	GREEN: "green",
	BLUE: "blue",
	BROWN: "brown",
	GRAY: "gray",
	SOURCE: "source",
	WHITE: "white",
}

## Colour of each drawable type.
const COLORS := {
	GREEN: Color(0.36, 0.72, 0.30),
	BLUE: Color(0.25, 0.52, 0.90),
	BROWN: Color(0.55, 0.37, 0.22),
	GRAY: Color(0.56, 0.57, 0.60),
	SOURCE: Color(0.45, 0.85, 0.95),
	WHITE: Color(0.92, 0.92, 0.90),
}


## Path of the saved mesh for a block type.
##
## [param type]: A drawable block type.
##
## Returns: Path of the .res file.
static func mesh_path(type: int) -> String:
	return "%s/%s.res" % [MESH_DIR, NAMES[type]]
