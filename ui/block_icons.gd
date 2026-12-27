## Block icons: small pictures of blocks seen from an isometric angle.
##
## An icon is drawn as an SVG with the three visible faces of each block, the
## farthest block first. Icons are kept, so each is drawn once.
class_name BlockIcons
extends RefCounted

## Width and height of an icon, in pixels.
const SIZE := 48
## Empty border around the blocks, in pixels.
const MARGIN := 2.0
## Brightness of the side faces relative to the top, right and left.
const RIGHT_SHADE := 0.72
const LEFT_SHADE := 0.86
## Brightness of the block edges relative to the top.
const EDGE_SHADE := 0.45
## Width of the block edges, in pixels.
const EDGE_WIDTH := 0.8

## Icons drawn so far, by their cells and colour.
static var _icons := {}


## Draws blocks of one colour.
##
## [param cells]: The cells with a block. The view is from the +x, +y, +z side.
## [param color]: The colour.
##
## Returns: The icon, with the blocks scaled to fill it.
static func draw(cells: Array[Vector3i], color: Color) -> Texture2D:
	var key := [cells, color]
	if not _icons.has(key):
		var image := Image.new()
		image.load_svg_from_string(_svg(cells, color))
		_icons[key] = ImageTexture.create_from_image(image)
	return _icons[key]


## Writes the SVG of an icon.
##
## [param cells]: The cells with a block.
## [param color]: The colour.
##
## Returns: The SVG text.
static func _svg(cells: Array[Vector3i], color: Color) -> String:
	var bounds := Rect2(_project(cells[0]), Vector2.ZERO)
	for cell in cells:
		for corner in 8:
			bounds = bounds.expand(_project(cell + Vector3i(corner & 1, (corner >> 1) & 1, corner >> 2)))
	var scale := (SIZE - 2.0 * MARGIN) / maxf(bounds.size.x, bounds.size.y)
	var offset := Vector2(SIZE, SIZE) / 2.0 - bounds.get_center() * scale
	var sorted_cells := cells.duplicate()
	sorted_cells.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.x + a.y + a.z < b.x + b.y + b.z)
	var edge := _shaded(color, EDGE_SHADE)
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d">' % [SIZE, SIZE]
	for cell: Vector3i in sorted_cells:
		var faces := {
			_shaded(color, 1.0): [Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(1, 1, 1), Vector3i(0, 1, 1)],
			_shaded(color, RIGHT_SHADE): [Vector3i(1, 0, 0), Vector3i(1, 1, 0), Vector3i(1, 1, 1), Vector3i(1, 0, 1)],
			_shaded(color, LEFT_SHADE): [Vector3i(0, 1, 0), Vector3i(1, 1, 0), Vector3i(1, 1, 1), Vector3i(0, 1, 1)],
		}
		for fill: String in faces:
			var points := ""
			for corner: Vector3i in faces[fill]:
				var point := _project(cell + corner) * scale + offset
				points += "%.2f,%.2f " % [point.x, point.y]
			svg += '<polygon points="%s" fill="#%s" stroke="#%s" stroke-width="%.1f" stroke-linejoin="round"/>' % [points, fill, edge, EDGE_WIDTH]
	return svg + "</svg>"


## Projects a grid corner onto the picture, before scaling.
##
## [param corner]: The corner, in grid coordinates.
##
## Returns: Its place, with y down.
static func _project(corner: Vector3i) -> Vector2:
	return Vector2((corner.x - corner.y) * cos(PI / 6.0), (corner.x + corner.y) * 0.5 - corner.z * BlockType.BLOCK_HEIGHT)


## Darkens a colour.
##
## [param color]: The colour.
## [param brightness]: Factor on its brightness.
##
## Returns: The colour as hexadecimal text without a #.
static func _shaded(color: Color, brightness: float) -> String:
	return Color(color.r * brightness, color.g * brightness, color.b * brightness).to_html(false)
