## Orbit camera: mouse-controlled view around a focus point on the ground.
##
## The camera sits at [member _distance] from [member _focus], at angle
## [member _yaw] around the vertical axis and [member _pitch] above the ground,
## looking at the focus. Middle drag turns, right drag moves, the wheel zooms.
## Keys: W/A/S/D move, Q/E turn, R/F tilt, T/G zoom.
class_name OrbitCamera
extends Camera3D

## Turn per pixel of mouse movement, in radians.
const ROTATE_SPEED := 0.008
## Distance factor per wheel step.
const ZOOM_STEP := 1.12
const MIN_DISTANCE := 4.0
const MAX_DISTANCE := 150.0
## Lowest pitch in radians, about 10 degrees.
const MIN_PITCH := 0.17
## Highest pitch in radians, about 85 degrees.
const MAX_PITCH := 1.48
## Key movement speed, in screen heights per second at the focus point.
const KEY_MOVE_SPEED := 0.6
## Key turn and tilt speed, in radians per second.
const KEY_TURN_SPEED := 1.5
## Key zoom, as a distance factor per second.
const KEY_ZOOM_FACTOR := 2.5

## Point the camera looks at and turns around.
var _focus := Vector3.ZERO
## Angle around the vertical axis, in radians; 0 is on the +z side.
var _yaw := 0.0
## Angle above the ground plane, in radians.
var _pitch := 0.7
## Distance from the focus point.
var _distance := 37.0


## Looks at a point, keeping the angles and distance.
##
## [param point]: The new focus point.
func focus_on(point: Vector3) -> void:
	_focus = point
	_update_transform()


## Mouse control: wheel zooms, middle drag turns, right drag moves.
##
## [param event]: The input event.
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


## Key control: turns held keys into equivalent mouse movements.
##
## [param delta]: Seconds since the last frame.
func _process(delta: float) -> void:
	var move := Vector2(_key_axis(KEY_A, KEY_D), _key_axis(KEY_W, KEY_S))
	var turn := Vector2(_key_axis(KEY_E, KEY_Q), _key_axis(KEY_F, KEY_R))
	var zoom := _key_axis(KEY_T, KEY_G)
	if move != Vector2.ZERO:
		# A drag pulls the ground; keys move the view, so the sign flips.
		var pixels_per_second := KEY_MOVE_SPEED * get_viewport().get_visible_rect().size.y
		_pan(-move * pixels_per_second * delta)
	if turn != Vector2.ZERO:
		_turn(turn * KEY_TURN_SPEED * delta / ROTATE_SPEED)
	if zoom != 0.0:
		_zoom(pow(KEY_ZOOM_FACTOR, zoom * delta))


## Axis value of a pair of physical keys.
##
## [param negative]: Key for the negative direction.
## [param positive]: Key for the positive direction.
##
## Returns: -1, 0 or 1.
func _key_axis(negative: Key, positive: Key) -> float:
	return float(Input.is_physical_key_pressed(positive)) - float(Input.is_physical_key_pressed(negative))


## Multiplies the distance by a factor, within the zoom limits.
##
## [param factor]: Distance factor; below 1 zooms in.
func _zoom(factor: float) -> void:
	_distance = clampf(_distance * factor, MIN_DISTANCE, MAX_DISTANCE)
	_update_transform()


## Turns the view: sideways changes the yaw, down raises the pitch.
##
## [param mouse_delta]: Mouse movement in pixels.
func _turn(mouse_delta: Vector2) -> void:
	_yaw -= mouse_delta.x * ROTATE_SPEED
	_pitch = clampf(_pitch + mouse_delta.y * ROTATE_SPEED, MIN_PITCH, MAX_PITCH)
	_update_transform()


## Moves the focus along the ground so the ground at the focus follows the cursor.
##
## [param mouse_delta]: Mouse movement in pixels.
func _pan(mouse_delta: Vector2) -> void:
	var world_per_pixel := 2.0 * _distance * tan(deg_to_rad(fov) / 2.0) / get_viewport().get_visible_rect().size.y
	var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	var away := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	# Up-down, one pixel covers 1 / sin(pitch) times as much ground.
	_focus += (-right * mouse_delta.x + away * mouse_delta.y / sin(_pitch)) * world_per_pixel
	_update_transform()


## Places the camera from the focus, angles and distance.
func _update_transform() -> void:
	var direction := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	look_at_from_position(_focus + direction * _distance, _focus)
