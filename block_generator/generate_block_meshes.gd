## Block mesh generator: saves one rounded block mesh per block type.
##
## Run from the project root after changing block shapes or colours:
##   godot --headless --path . --script res://block_generator/generate_block_meshes.gd
extends SceneTree

# Loaded by path: global class names may not be registered under --script.
const BlockTypeScript := preload("res://world/blocks/block_type.gd")
const RoundedBlockScript := preload("res://world/blocks/rounded_block.gd")


## Builds and saves every mesh, then quits.
func _init() -> void:
	DirAccess.make_dir_recursive_absolute(BlockTypeScript.mesh_path(BlockTypeScript.WHITE).get_base_dir())
	for type in BlockTypeScript.drawable_types():
		var mesh: ArrayMesh = RoundedBlockScript.build(Vector3(1.0, BlockTypeScript.BLOCK_HEIGHT, 1.0))
		var material := StandardMaterial3D.new()
		material.albedo_color = BlockTypeScript.block(type).color
		material.roughness = 0.7
		mesh.surface_set_material(0, material)
		var path: String = BlockTypeScript.mesh_path(type)
		var err := ResourceSaver.save(mesh, path)
		print("%s: %s" % [path, error_string(err)])
	quit()
