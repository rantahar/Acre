## Steward model: the two-block figure of a steward, a body and a head.
##
## The body is a rounded block narrower than a map block, so it floats on top
## of one; the head is a cube a bit narrower than the body, with rounder
## edges, just above it. The whole figure is a bit taller than a map block.
## Everything is SCALE times the sizes below. The figure floats a little
## above the ground and faces +z. The node's origin is the centre of the floor
## under the figure. A placeholder until the model is designed.
class_name StewardModel
extends Node3D

## Size of the figure relative to the sizes below.
const SCALE := 1.0
## Body width and depth, in block widths, before SCALE.
const BODY_WIDTH := 0.8
## Body height, in block widths, before SCALE.
const BODY_HEIGHT := 0.85
## Edge length of the cube head, before SCALE.
const HEAD_SIZE := 0.6
## Bevels, before SCALE; the head's is larger to make it look rounder.
const BODY_BEVEL := 0.12
const HEAD_BEVEL := 0.18
## Gap under the body (floating) and between body and head, before SCALE.
const HOVER := 0.1
const NECK := 0.05
## Height of the whole figure above its floor, in world units.
const HEIGHT := SCALE * (HOVER + BODY_HEIGHT + NECK + HEAD_SIZE)
## Height of the middle of the body above the floor, in world units.
const BODY_MIDDLE := SCALE * (HOVER + BODY_HEIGHT / 2.0)
## Distance from the centre to the front of the body, in world units.
const BODY_FRONT := SCALE * BODY_WIDTH / 2.0
const BODY_COLOR := Color(0.93, 0.87, 0.72)
const HEAD_COLOR := Color(0.97, 0.94, 0.85)


func _ready() -> void:
	var body_size := Vector3(BODY_WIDTH, BODY_HEIGHT, BODY_WIDTH) * SCALE
	var body := _part(RoundedBlock.build(body_size, BODY_BEVEL * SCALE), BODY_COLOR)
	body.position.y = BODY_MIDDLE
	add_child(body)
	var head_size := HEAD_SIZE * SCALE
	var head := _part(RoundedBlock.build(Vector3.ONE * head_size, HEAD_BEVEL * SCALE), HEAD_COLOR)
	head.position.y = SCALE * (HOVER + BODY_HEIGHT + NECK) + head_size / 2.0
	add_child(head)


## A mesh instance drawing `mesh` in a plain material of `color`.
func _part(mesh: ArrayMesh, color: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.7
	mesh.surface_set_material(0, material)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	return instance
