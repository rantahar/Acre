## Rounded block mesh: a chamfered box that is shaded to look rounded.
##
## The mesh has 26 polygons: 6 flat faces, 12 bevel strips along the edges
## and 8 corner triangles, 44 triangles in all. Every vertex carries the
## normal of the face it belongs to, so the light blends smoothly across each
## bevel from one face to the next (smooth shading). That makes the edges and
## corners look round without the geometry being round.
##
## Geometry: the box spans -half..half on each axis. Each flat face is that
## face shrunk by `bevel` on its four sides, so it lies on the plane
## x = ±half.x (say) and covers -inner..inner in the other two axes, with
## inner = half - bevel. The mesh has only these 24 face-corner vertices: the
## bevel strips and corner triangles reuse them and add no new positions.
## Every vertex position therefore has `half` in one component (the face's
## axis) and `inner` in the other two.
##
## Helper parameters used throughout:
##   half: Half the box size; the face planes sit at ±half.
##   inner: half - bevel; the half-extent of each flat face in its own plane.
##   axis: 0, 1 or 2 for x, y, z: the axis a face is perpendicular to.
##   side: -1 or 1, which of the two faces on `axis` (e.g. axis 1, side 1 is
##     the top). Three axes times two sides give the six faces.
##   signs: A Vector3i of -1/1 per axis picking one of the box's 8 corners.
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


## Adds the flat face on `axis` at `side`: a quad over its four corners.
##
## Args:
##   st: SurfaceTool to add the triangles to.
##   half: Half the box size.
##   inner: Half-extent of the flat faces (half - bevel).
##   axis: Axis the face is perpendicular to.
##   side: -1 or 1, which face on `axis`.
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


## Adds the bevel strip between the face on `a` at `side_a` and the face on
## `b` at `side_b`.
##
## The strip runs along the third axis `c` and joins the facing edges of the
## two flat faces: two vertices from face a and two from face b, each pair at
## both ends (-1, 1) of `c`.
##
## Args:
##   st: SurfaceTool to add the triangles to.
##   half: Half the box size.
##   inner: Half-extent of the flat faces (half - bevel).
##   a: Axis of the first face.
##   side_a: -1 or 1, which face on `a`.
##   b: Axis of the second face, different from `a`.
##   side_b: -1 or 1, which face on `b`.
static func _add_edge(
	st: SurfaceTool, half: Vector3, inner: Vector3, a: int, side_a: int, b: int, side_b: int
) -> void:
	var c := 3 - a - b
	var normal_a := Vector3.ZERO
	normal_a[a] = side_a
	var normal_b := Vector3.ZERO
	normal_b[b] = side_b
	var quad := []
	# Along face a's edge one way, then back along face b's edge, so the
	# corners go around the strip as _add_quad needs.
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


## Adds the corner triangle joining the three faces that meet at `signs`.
##
## Its vertices are the corner of each of the three flat faces nearest to the
## box corner `signs`.
##
## Args:
##   st: SurfaceTool to add the triangles to.
##   half: Half the box size.
##   inner: Half-extent of the flat faces (half - bevel).
##   signs: Box corner as -1/1 per axis.
static func _add_corner(st: SurfaceTool, half: Vector3, inner: Vector3, signs: Vector3i) -> void:
	var triangle := []
	for axis in 3:
		# The corner of the flat face on `axis` nearest to the box corner.
		var position := Vector3(signs) * inner
		position[axis] = signs[axis] * half[axis]
		var normal := Vector3.ZERO
		normal[axis] = signs[axis]
		triangle.append([position, normal])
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
