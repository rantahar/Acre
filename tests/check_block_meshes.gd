## Block mesh check: the saved block meshes match the generator's output.
##
## For every block type, checks that the saved mesh has one surface with the
## same positions and normals as a fresh RoundedBlock.build, and a
## StandardMaterial3D of the type's colour. Run after
## block_generator/generate_block_meshes.gd. Exits with code 1 if any check fails.
##
## Run with:
## godot --headless --path . --script res://tests/check_block_meshes.gd
extends SceneTree

const BlockTypeScript := preload("res://world/blocks/block_type.gd")
const RoundedBlockScript := preload("res://world/blocks/rounded_block.gd")

var _failures := 0


## Checks every block type and quits with the result.
func _init() -> void:
	var expected: ArrayMesh = RoundedBlockScript.build(
		Vector3(1.0, BlockTypeScript.BLOCK_HEIGHT, 1.0)
	)
	var want := expected.surface_get_arrays(0)
	for type in BlockTypeScript.drawable_types():
		_check(type, want)
	print("block meshes: %s" % ("ok" if _failures == 0 else "%d failures" % _failures))
	quit(1 if _failures > 0 else 0)


## Checks the saved mesh of a block type.
##
## [param type]: The block type.
## [param want]: Surface arrays of the freshly built mesh.
func _check(type: int, want: Array) -> void:
	var path: String = BlockTypeScript.mesh_path(type)
	if not FileAccess.file_exists(path):
		_fail(path, "missing")
		return
	# Bypass the cache so the file on disk is checked.
	var mesh := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	if mesh == null:
		_fail(path, "not an ArrayMesh")
		return
	if mesh.get_surface_count() != 1:
		_fail(path, "%d surfaces" % mesh.get_surface_count())
		return
	var got := mesh.surface_get_arrays(0)
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		if not _same_vectors(got[slot], want[slot]):
			_fail(path, "array %d differs from RoundedBlock.build" % slot)
	var material := mesh.surface_get_material(0) as StandardMaterial3D
	if material == null:
		_fail(path, "no StandardMaterial3D")
	elif not material.albedo_color.is_equal_approx(BlockTypeScript.block(type).color):
		_fail(path, "colour %s" % material.albedo_color)


## Whether two vector arrays have the same size and approximately equal vectors.
##
## [param a]: First array.
## [param b]: Second array.
##
## Returns: True if the arrays match.
func _same_vectors(a: PackedVector3Array, b: PackedVector3Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if not a[i].is_equal_approx(b[i]):
			return false
	return true


## Counts a failure and reports it.
##
## [param path]: Path of the mesh.
## [param message]: What went wrong.
func _fail(path: String, message: String) -> void:
	_failures += 1
	push_error("%s: %s" % [path, message])
