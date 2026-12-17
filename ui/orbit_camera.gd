## Orbit camera: mouse-controlled view around a focus point on the ground.
##
## Middle drag turns the view around the focus point, right drag moves the view
## along the ground, and the wheel zooms in and out. Moving keeps the ground
## at the focus point under the cursor, so far-away ground does not race
## past when grabbed near the horizon.
class_name OrbitCamera
extends Camera3D

## Turn per pixel of mouse movement, in radians.
const ROTATE_SPEED := 0.008
## Distance factor per wheel step.
const ZOOM_STEP := 1.12
const MIN_DISTANCE := 4.0
const MAX_DISTANCE := 150.0
## Pitch limits in radians: about 10 and 85 degrees above the ground.
const MIN_PITCH := 0.17
const MAX_PITCH := 1.48

## Point the camera looks at and turns around.
var focus := Vector3.ZERO
## Angle around the vertical axis, in radians.
var yaw := 0.0
## Angle above the ground plane, in radians.
var pitch := 0.7
## Distance from the focus point.
var distance := 37.0


## Moves the view so that it looks at `point`.
func focus_on(point: Vector3) -> void:
	focus = point
	_update_transform()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(1.0 / ZOOM_STEP)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(ZOOM_STEP)
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			_turn(event.relative)
		elif event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			_pan(event.relative)


func _zoom(factor: float) -> void:
	distance = clampf(distance * factor, MIN_DISTANCE, MAX_DISTANCE)
	_update_transform()


func _turn(mouse_delta: Vector2) -> void:
	yaw -= mouse_delta.x * ROTATE_SPEED
	pitch = clampf(pitch + mouse_delta.y * ROTATE_SPEED, MIN_PITCH, MAX_PITCH)
	_update_transform()


## Moves the focus along the ground by a mouse movement in pixels, scaled so
## the ground at the focus point follows the cursor.
func _pan(mouse_delta: Vector2) -> void:
	var world_per_pixel := 2.0 * distance * tan(deg_to_rad(fov) / 2.0) / get_viewport().get_visible_rect().size.y
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var away := Vector3(-sin(yaw), 0.0, -cos(yaw))
	focus += (-right * mouse_delta.x + away * mouse_delta.y / sin(pitch)) * world_per_pixel
	_update_transform()


func _update_transform() -> void:
	var direction := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	look_at_from_position(focus + direction * distance, focus)
