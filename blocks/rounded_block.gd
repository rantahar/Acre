## Rounded block mesh: a chamfered box that is shaded to look rounded.
##
## The mesh has 26 polygons: 6 flat faces, 12 bevel strips along the edges
## and 8 corner triangles, 44 triangles in all. Every vertex carries the
## normal of the face it belongs to, so the light blends smoothly across each
## bevel from one face to the next (smooth shading). That makes the edges and
## corners look round without the geometry being round.
class_name RoundedBlock
extends RefCounted


## Builds a block mesh centred on the origin.
##
## Args:
##   size: Edge lengths along x, y and z (Godot axes, y up).
##   bevel: Width of the edge bevel, less than half the shortest edge.
##
## Returns:
##   An ArrayMesh with one surface.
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


## A vertex of the flat face on `axis` at `side`, at the face corner given by
## `signs` (the component on `axis` is ignored). Returns [position, normal].
static func _vertex(half: Vector3, inner: Vector3, axis: int, side: int, signs: Vector3i) -> Array:
	var position := Vector3(signs) * inner
	position[axis] = side * half[axis]
	var normal := Vector3.ZERO
	normal[axis] = side
	return [position, normal]


## Adds the flat face on `axis` at `side`.
static func _add_face(st: SurfaceTool, half: Vector3, inner: Vector3, axis: int, side: int) -> void:
	var u := (axis + 1) % 3
	var v := (axis + 2) % 3
	var quad := []
	for corner in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
		var signs := Vector3i.ZERO
		signs[u] = corner.x
		signs[v] = corner.y
		quad.append(_vertex(half, inner, axis, side, signs))
	_add_quad(st, quad)


## Adds the bevel strip between the face on `a` at `side_a` and the face on
## `b` at `side_b`.
static func _add_edge(
	st: SurfaceTool, half: Vector3, inner: Vector3, a: int, side_a: int, b: int, side_b: int
) -> void:
	var c := 3 - a - b
	var quad := []
	for end in [-1, 1]:
		var signs := Vector3i.ZERO
		signs[a] = side_a
		signs[b] = side_b
		signs[c] = end
		quad.append(_vertex(half, inner, a, side_a, signs))
	for end in [1, -1]:
		var signs := Vector3i.ZERO
		signs[a] = side_a
		signs[b] = side_b
		signs[c] = end
		quad.append(_vertex(half, inner, b, side_b, signs))
	_add_quad(st, quad)


## Adds the corner triangle joining the three faces that meet at `signs`.
static func _add_corner(st: SurfaceTool, half: Vector3, inner: Vector3, signs: Vector3i) -> void:
	var triangle := []
	for axis in 3:
		triangle.append(_vertex(half, inner, axis, signs[axis], signs))
	_add_triangle(st, triangle[0], triangle[1], triangle[2])


## Adds a quad given as four [position, normal] vertices in order around it.
static func _add_quad(st: SurfaceTool, quad: Array) -> void:
	_add_triangle(st, quad[0], quad[1], quad[2])
	_add_triangle(st, quad[0], quad[2], quad[3])


## Adds a triangle of [position, normal] vertices, wound clockwise as seen
## from outside (Godot's front-face order). The box is centred on the origin,
## so the triangle's centre points outward.
static func _add_triangle(st: SurfaceTool, a: Array, b: Array, c: Array) -> void:
	var outward: Vector3 = a[0] + b[0] + c[0]
	var order := [a, b, c]
	if (b[0] - a[0]).cross(c[0] - a[0]).dot(outward) > 0.0:
		order = [a, c, b]
	for vertex in order:
		st.set_normal(vertex[1])
		st.add_vertex(vertex[0])
