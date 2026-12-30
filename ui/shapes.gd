## Shapes: the shapes a drag with the build or remove tool makes.
class_name Shapes
extends RefCounted

## One block where the drag starts, a straight line, a flat rectangle, a
## stairway, a filled box, or the walls and roof of a box.
enum Kind { SINGLE, LINE, AREA, STAIRS, CUBE, HOLLOW_CUBE }

## Names of the shapes, by [enum Kind] value.
const NAMES: Array[String] = ["Single", "Line", "Area", "Stairs", "Cube", "Hollow cube"]
## Opposite corner of the shape in its icon, from the start cell, and its height,
## by [enum Kind] value. Stairs climb away from the viewer.
const ICON_CORNERS: Array[Vector3i] = [
	Vector3i.ZERO, Vector3i(3, 0, 0), Vector3i(2, 2, 0),
	Vector3i(-3, 0, 0), Vector3i(2, 2, 2), Vector3i(3, 3, 3),
]


## Whether a shape is a box, whose height needs a second click.
##
## [param kind]: The [enum Kind].
##
## Returns: True for a cube and a hollow cube.
static func is_box(kind: int) -> bool:
	return kind == Kind.CUBE or kind == Kind.HOLLOW_CUBE


## Whether the remove tool can make a shape.
##
## [param kind]: The [enum Kind].
##
## Returns: True for all but stairs and a hollow cube.
static func can_remove(kind: int) -> bool:
	return kind != Kind.STAIRS and kind != Kind.HOLLOW_CUBE


## Lists the cells of a shape.
##
## [param drag]: The drag that sets its corners.
## [param kind]: The [enum Kind].
##
## Returns: The cells.
static func cells(drag: OrderDrag, kind: int) -> Array[Vector3i]:
	match kind:
		Kind.SINGLE:
			return [drag.start_cell]
		Kind.LINE:
			return drag.line_cells()
		Kind.STAIRS:
			return drag.stair_cells()
		Kind.HOLLOW_CUBE:
			return drag.hollow_cells()
	return drag.cells()


## Draws a shape's icon in the colour of a block type. The hollow cube
## is drawn without its two near walls, to show that it is empty.
##
## [param kind]: The [enum Kind].
## [param type]: The block type.
##
## Returns: The icon.
static func icon(kind: int, type: int) -> Texture2D:
	var corner := ICON_CORNERS[kind]
	var drag := OrderDrag.new(Vector3i.ZERO)
	drag.end_cell = Vector3i(corner.x, corner.y, 0)
	drag.height = corner.z
	var icon_cells := cells(drag, kind)
	if kind == Kind.HOLLOW_CUBE:
		icon_cells = icon_cells.filter(func(cell: Vector3i) -> bool: return cell.x == 0 or cell.y == 0 or cell.z == corner.z)
	return BlockIcons.draw(icon_cells, BlockType.block(type).color)
