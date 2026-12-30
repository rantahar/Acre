## Rounded block check: the generated block mesh is a closed, outward box.
##
## For each case, checks the triangle and position counts, that every vertex
## lies on the flat face its normal names, that every edge is shared once in
## each direction, that triangles are clockwise from outside, that normals
## point outward, and that the bounds equal the size. Exits with code 1 if any
## check fails.
##
## Run with:
## godot --headless --path . --script res://tests/check_rounded_block.gd
extends SceneTree

const RoundedBlockScript := preload("res://world/blocks/rounded_block.gd")
const BlockTypeScript := preload("res://world/blocks/block_type.gd")

## Size and bevel pairs to check.
const CASES := [
	[Vector3.ONE, 0.12],
	[Vector3(1.0, BlockTypeScript.BLOCK_HEIGHT, 1.0), 0.12],
	[Vector3(2.0, 0.5, 1.5), 0.2],
]
## Triangles in a block mesh: 6 faces and 12 bevel strips of two, plus 8 corners.
const TRIANGLES := 44
## Distinct vertex positions: 4 corners of each of the 6 flat faces.
const POSITIONS := 24
const EPSILON := 1e-5

var _failures := 0


## Checks every case and quits with the result.
func _init() -> void:
	for case in CASES:
		_check(case[0], case[1])
	print("rounded block: %s" % ("ok" if _failures == 0 else "%d failures" % _failures))
	quit(1 if _failures > 0 else 0)


## Checks one mesh built with a size and bevel.
##
## [param size]: Edge lengths.
## [param bevel]: Bevel width.
func _check(size: Vector3, bevel: float) -> void:
	var label := "size %s bevel %s" % [size, bevel]
	var mesh: ArrayMesh = RoundedBlockScript.build(size, bevel)
	if mesh.get_surface_count() != 1:
		_fail(label, "%d surfaces" % mesh.get_surface_count())
		return
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	# SurfaceTool leaves the mesh unindexed unless index() is called.
	var indices := PackedInt32Array(range(vertices.size()))
	if arrays[Mesh.ARRAY_INDEX] != null:
		indices = arrays[Mesh.ARRAY_INDEX]
	if indices.size() != TRIANGLES * 3:
		_fail(label, "%d triangles" % (indices.size() / 3))
	var half := size / 2.0
	var inner := half - Vector3.ONE * bevel
	var positions := {}
	var edges := {}
	for t in indices.size() / 3:
		var corner := []
		for k in 3:
			corner.append(indices[t * 3 + k])
		var a := vertices[corner[0]]
		var b := vertices[corner[1]]
		var c := vertices[corner[2]]
		var centre := (a + b + c) / 3.0
		# Clockwise from outside: the cross product points inward.
		var winding := (b - a).cross(c - a)
		if winding.dot(centre) >= 0.0:
			_fail(label, "triangle %d not clockwise from outside" % t)
		for k in 3:
			var p := vertices[corner[k]]
			var n := normals[corner[k]]
			positions[_key(p)] = true
			if not _on_face(p, n, half, inner):
				_fail(label, "vertex %s normal %s off its face" % [p, n])
			if n.dot(-winding) <= 0.0:
				_fail(label, "triangle %d normal %s points inward" % [t, n])
			var edge := [_key(p), _key(vertices[corner[(k + 1) % 3]])]
			edges[edge] = edges.get(edge, 0) + 1
	if positions.size() != POSITIONS:
		_fail(label, "%d distinct positions" % positions.size())
	for edge in edges:
		if edges[edge] != 1 or edges.get([edge[1], edge[0]], 0) != 1:
			_fail(label, "edge %s not shared once each way" % [edge])
	var aabb := mesh.get_aabb()
	if not aabb.position.is_equal_approx(-half) or not aabb.size.is_equal_approx(size):
		_fail(label, "bounds %s" % aabb)


## Whether a position lies on the flat face a unit axis normal names: ±half on
## the normal's axis, on its side, and ±inner on the other two.
##
## [param p]: Vertex position.
## [param n]: Vertex normal.
## [param half]: Half the box size.
## [param inner]: Half-extent of the flat faces, half minus the bevel.
##
## Returns: True if the position lies on that face.
func _on_face(p: Vector3, n: Vector3, half: Vector3, inner: Vector3) -> bool:
	var axis := -1
	for i in 3:
		if absf(absf(n[i]) - 1.0) < EPSILON:
			axis = i
	if axis < 0 or not is_equal_approx(n.length(), 1.0):
		return false
	for i in 3:
		var expected := half[i] if i == axis else inner[i]
		if absf(absf(p[i]) - expected) > EPSILON:
			return false
	return signf(p[axis]) == n[axis]


## A position rounded to a string, as a key for matching vertices.
##
## [param p]: The position.
##
## Returns: The key.
func _key(p: Vector3) -> String:
	return "%.4f,%.4f,%.4f" % [p.x, p.y, p.z]


## Counts a failure and reports the first 20.
##
## [param label]: The case.
## [param message]: What went wrong.
func _fail(label: String, message: String) -> void:
	_failures += 1
	if _failures <= 20:
		push_error("%s: %s" % [label, message])
