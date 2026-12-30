## Rounded block mesh: a chamfered box that is shaded to look rounded.
##
## The box spans -half..half on each axis. Each flat face lies on a plane
## at ±half and covers -inner..inner in the other two axes, with
## inner = half - bevel. Bevel strips along the edges and triangles at the
## corners join the faces. Each vertex has its face's normal, so the bevels
## shade smoothly.
class_name RoundedBlock
extends RefCounted


## Builds a block mesh centred on the origin.
##
## [param size]: Edge lengths along x, y and z, y up.
## [param bevel]: Bevel width, less than half the shortest edge.
##
## Returns: The mesh.
static func build(size: Vector3 = Vector3.ONE, bevel: float = 0.12) -> ArrayMesh:
	var half := size / 2.0
	var inner := half - Vector3.ONE * bevel
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in 3:
		for side in [-1, 1]:
			_add_face(st, half, inner, axis, side)
	for a in 3:
		var b := (a + 1) % 3
		for side_a in [-1, 1]:
			for side_b in [-1, 1]:
				_add_edge(st, half, inner, a, side_a, b, side_b)
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			for sz in [-1, 1]:
				_add_corner(st, half, inner, Vector3i(sx, sy, sz))
	return st.commit()


## Adds a flat face.
##
## [param st]: Surface tool.
## [param half]: Half the box size.
## [param inner]: Half the flat face size, half - bevel.
## [param axis]: Axis the face is perpendicular to, 0 to 2.
## [param side]: -1 or 1, which face on [param axis].
static func _add_face(st: SurfaceTool, half: Vector3, inner: Vector3, axis: int, side: int) -> void:
	var u := (axis + 1) % 3
	var v := (axis + 2) % 3
	var normal := Vector3.ZERO
	normal[axis] = side
	var quad := []
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var position := Vector3.ZERO
		position[axis] = side * half[axis]
		position[u] = corner.x * inner[u]
		position[v] = corner.y * inner[v]
		quad.append([position, normal])
	_add_quad(st, quad)


## Adds the bevel strip between two flat faces on different axes.
##
## [param st]: Surface tool.
## [param half]: Half the box size.
## [param inner]: Half the flat face size, half - bevel.
## [param a]: Axis of the first face.
## [param side_a]: Side of the first face, -1 or 1.
## [param b]: Axis of the second face.
## [param side_b]: Side of the second face, -1 or 1.
static func _add_edge(
	st: SurfaceTool, half: Vector3, inner: Vector3, a: int, side_a: int, b: int, side_b: int
) -> void:
	var c := 3 - a - b
	var normal_a := Vector3.ZERO
	normal_a[a] = side_a
	var normal_b := Vector3.ZERO
	normal_b[b] = side_b
	var quad := []
	for end in [-1, 1]:
		var position := Vector3.ZERO
		position[a] = side_a * half[a]
		position[b] = side_b * inner[b]
		position[c] = end * inner[c]
		quad.append([position, normal_a])
	for end in [1, -1]:
		var position := Vector3.ZERO
		position[a] = side_a * inner[a]
		position[b] = side_b * half[b]
		position[c] = end * inner[c]
		quad.append([position, normal_b])
	_add_quad(st, quad)


## Adds the triangle joining the three faces at a box corner.
##
## [param st]: Surface tool.
## [param half]: Half the box size.
## [param inner]: Half the flat face size, half - bevel.
## [param signs]: The box corner, -1 or 1 per axis.
static func _add_corner(st: SurfaceTool, half: Vector3, inner: Vector3, signs: Vector3i) -> void:
	var triangle := []
	for axis in 3:
		var position := Vector3(signs) * inner
		position[axis] = signs[axis] * half[axis]
		var normal := Vector3.ZERO
		normal[axis] = signs[axis]
		triangle.append([position, normal])
	_add_triangle(st, triangle[0], triangle[1], triangle[2])


## Adds a quad as two triangles.
##
## [param st]: Surface tool.
## [param quad]: Four [position, normal] vertices in order around the quad.
static func _add_quad(st: SurfaceTool, quad: Array) -> void:
	_add_triangle(st, quad[0], quad[1], quad[2])
	_add_triangle(st, quad[0], quad[2], quad[3])


## Adds a triangle wound clockwise as seen from outside the box.
##
## [param st]: Surface tool.
## [param a]: First vertex, [position, normal].
## [param b]: Second vertex, [position, normal].
## [param c]: Third vertex, [position, normal].
static func _add_triangle(st: SurfaceTool, a: Array, b: Array, c: Array) -> void:
	var outward: Vector3 = a[0] + b[0] + c[0]
	var order := [a, b, c]
	if (b[0] - a[0]).cross(c[0] - a[0]).dot(outward) > 0.0:
		order = [a, c, b]
	for vertex in order:
		st.set_normal(vertex[1])
		st.add_vertex(vertex[0])
