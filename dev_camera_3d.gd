extends Camera3D
class_name DevFreeCamera

## Free-fly "noclip" camera for scene inspection / debugging.
## WASD - move horizontally, Q/E - down/up, mouse - look around,
## Shift - sprint, scroll wheel - adjust move speed.
##
## SETUP:
## 1. Add a Camera3D anywhere in your scene, attach this script.
## 2. Right-click (or press the toggle key) to capture the mouse and start
##    flying; press it again (or Escape) to release the mouse.

@export_group("Movement")
@export var move_speed: float = 8.0
@export var sprint_multiplier: float = 3.0
@export var acceleration: float = 12.0            # higher = snappier stop/start
@export var min_speed: float = 1.0
@export var max_speed: float = 100.0
@export var speed_scroll_step: float = 2.0

@export_group("Look")
@export var mouse_sensitivity: float = 0.15         # degrees per pixel
@export var pitch_limit_deg: float = 89.0
@export var toggle_capture_with_right_click: bool = true

var _capturing: bool = false
var _velocity: Vector3 = Vector3.ZERO
var _yaw: float = 0.0
var _pitch: float = 0.0


func _ready() -> void:
	_yaw = rotation_degrees.y
	_pitch = rotation_degrees.x


func _unhandled_input(event: InputEvent) -> void:
	if toggle_capture_with_right_click and event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_set_capture(event.pressed)

	if event is InputEventMouseButton and _capturing:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			move_speed = clamp(move_speed + speed_scroll_step, min_speed, max_speed)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			move_speed = clamp(move_speed - speed_scroll_step, min_speed, max_speed)

	if event is InputEventMouseMotion and _capturing:
		_yaw -= event.relative.x * mouse_sensitivity
		_pitch -= event.relative.y * mouse_sensitivity
		_pitch = clamp(_pitch, -pitch_limit_deg, pitch_limit_deg)
		rotation_degrees = Vector3(_pitch, _yaw, 0.0)

	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_set_capture(false)


func _process(delta: float) -> void:
	var input_dir := Vector3.ZERO

	if _capturing:
		if Input.is_key_pressed(KEY_W):
			input_dir -= transform.basis.z
		if Input.is_key_pressed(KEY_S):
			input_dir += transform.basis.z
		if Input.is_key_pressed(KEY_A):
			input_dir -= transform.basis.x
		if Input.is_key_pressed(KEY_D):
			input_dir += transform.basis.x
		if Input.is_key_pressed(KEY_E):
			input_dir += Vector3.UP
		if Input.is_key_pressed(KEY_Q):
			input_dir -= Vector3.UP

	input_dir = input_dir.normalized()

	var current_speed := move_speed
	if Input.is_key_pressed(KEY_SHIFT):
		current_speed *= sprint_multiplier

	var target_velocity := input_dir * current_speed
	_velocity = _velocity.lerp(target_velocity, clamp(acceleration * delta, 0.0, 1.0))

	global_position += _velocity * delta


func _set_capture(capture: bool) -> void:
	_capturing = capture
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE
