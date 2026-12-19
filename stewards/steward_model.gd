## Steward model: the figure of a steward, a body and a head.
##
## A rounded block body hovering above the floor and a rounder cube head above
## it. The figure faces +z; its origin is the floor centre. Sizes are in block
## widths, before [constant SCALE]. A placeholder.
class_name StewardModel
extends Node3D

## Factor applied to every size of the figure.
const SCALE := 1.0
## Body width and depth.
const BODY_WIDTH := 0.8
const BODY_HEIGHT := 0.85
## Edge length of the cube head.
const HEAD_SIZE := 0.6
## Width of the rounded edges of the body.
const BODY_BEVEL := 0.12
const HEAD_BEVEL := 0.18
## Gap under the body.
const HOVER := 0.1
## Gap between body and head.
const NECK := 0.05
## Height of the figure, in world units.
const HEIGHT := SCALE * (HOVER + BODY_HEIGHT + NECK + HEAD_SIZE)
## Height of the middle of the body, in world units.
const BODY_MIDDLE := SCALE * (HOVER + BODY_HEIGHT / 2.0)
## Distance from the centre to the front of the body, in world units.
const BODY_FRONT := SCALE * BODY_WIDTH / 2.0
const BODY_COLOR := Color(0.93, 0.87, 0.72)
const HEAD_COLOR := Color(0.97, 0.94, 0.85)


## Builds the body and head and adds them as children.
func _ready() -> void:
	var body_size := Vector3(BODY_WIDTH, BODY_HEIGHT, BODY_WIDTH) * SCALE
	var body := _part(RoundedBlock.build(body_size, BODY_BEVEL * SCALE), BODY_COLOR)
	body.position.y = BODY_MIDDLE
	add_child(body)
	var head_size := HEAD_SIZE * SCALE
	var head := _part(RoundedBlock.build(Vector3.ONE * head_size, HEAD_BEVEL * SCALE), HEAD_COLOR)
	head.position.y = SCALE * (HOVER + BODY_HEIGHT + NECK) + head_size / 2.0
	add_child(head)


## A mesh instance with a plain material set on the mesh, so the mesh should not be shared.
##
## [param mesh]: The mesh.
## [param color]: Albedo colour.
##
## Returns: The new mesh instance.
func _part(mesh: ArrayMesh, color: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.7
	mesh.surface_set_material(0, material)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	return instance
