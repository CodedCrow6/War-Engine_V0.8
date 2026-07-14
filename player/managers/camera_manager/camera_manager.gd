class_name PlayerCameraManager
extends Node3D

# ══════════════════════════════════════════════════════════════════════════════
# Configuration: Mouse Look
# ══════════════════════════════════════════════════════════════════════════════

@export_category("Mouse Look")
@export var mouse_sensitivity: float = 0.15
@export var min_pitch: float = -60.0
@export var max_pitch: float = 89.0
@export var max_freelook_yaw: float = 80.0

# ══════════════════════════════════════════════════════════════════════════════
# Configuration: Leaning
# ══════════════════════════════════════════════════════════════════════════════

@export_category("Leaning")
@export var lean_left_rot: Vector3  = Vector3(0.0, 0.0, 25.4)
@export var lean_right_rot: Vector3 = Vector3(0.0, 0.0, -25.4)
@export var lean_speed_lerp: float  = 6.0

# ══════════════════════════════════════════════════════════════════════════════
# Configuration: Headbob
# ══════════════════════════════════════════════════════════════════════════════

@export_category("Headbob")
@export var enable_headbob: bool          = false
@export var bob_frequency: float          = 7.5
@export var bob_height: float             = 0.03
@export var bob_sway: float               = 0.02
@export var bob_sprint_multiplier: float  = 1.4
@export var bob_lerp_speed: float         = 10.0


# ══════════════════════════════════════════════════════════════════════════════
# Configuration: Node References
# ══════════════════════════════════════════════════════════════════════════════

@export_category("Node References")
@export var camera_pivot: Node3D
@export var camera: Camera3D
@export var player: CharacterBody3D

# ══════════════════════════════════════════════════════════════════════════════
# Runtime State
# ══════════════════════════════════════════════════════════════════════════════

var yaw: float   = 0.0
var pitch: float = 0.0

var _target_lean_rotation: Vector3 = Vector3.ZERO
var _base_remote_pos: Vector3

var bob_timer: float     = 0.0
var bob_intensity: float = 0.0
var last_bob_value: float = 0.0

## Emitted each bob cycle so PlayerController can trigger footstep audio
## without needing to own any bob state itself.
signal bob_step

# ══════════════════════════════════════════════════════════════════════════════
# Lifecycle
# ══════════════════════════════════════════════════════════════════════════════

func _ready() -> void:
	# Resolve the RemoteTransform3D that drives the weapon mount
	var remote := camera.get_node_or_null("RemoteTransform3D") as RemoteTransform3D
	if remote:
		_base_remote_pos = remote.position
	
	if player:
		yaw   = player.rotation_degrees.y
		pitch = camera_pivot.rotation_degrees.x

# ══════════════════════════════════════════════════════════════════════════════
# Input
# ══════════════════════════════════════════════════════════════════════════════

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if Input.is_action_pressed("freelook"):
			_handle_mouse_freelook(event)
		else:
			_handle_mouse_look(event)
	
	if Input.is_action_pressed("lean_left"):
		_target_lean_rotation = lean_left_rot
	elif Input.is_action_pressed("lean_right"):
		_target_lean_rotation = lean_right_rot
	else:
		_target_lean_rotation = Vector3.ZERO
	
	

# ══════════════════════════════════════════════════════════════════════════════
# Public API
# ══════════════════════════════════════════════════════════════════════════════

## Called by PlayerController each physics frame with the state it needs.
## Keeping this as an explicit call (rather than _process) means the camera
## always updates after movement, avoiding a one-frame lag.
func update(delta: float, is_sprinting: bool, horizontal_speed: float, on_floor: bool) -> void:
	_handle_lean(delta)
	_handle_headbob(delta, is_sprinting, horizontal_speed, on_floor)

## Called by PlayerController when aim state changes.
## Repositions the weapon mount RemoteTransform to align with the camera.
func set_aim(is_aiming: bool, aim_offset: Vector3 = Vector3.ZERO) -> void:
	var remote := camera.get_node_or_null("RemoteTransform3D") as RemoteTransform3D
	if not remote:
		return
	if is_aiming:
		remote.position = aim_offset
	else:
		remote.position = _base_remote_pos

## Returns the current lean direction for WeaponManager to consume.
## -1 = leaning left, 0 = upright, 1 = leaning right.
func get_lean_direction() -> int:
	if _target_lean_rotation == lean_left_rot:
		return -1
	elif _target_lean_rotation == lean_right_rot:
		return 1
	return 0

# ══════════════════════════════════════════════════════════════════════════════
# Internal
# ══════════════════════════════════════════════════════════════════════════════

func _handle_mouse_freelook(event: InputEventMouseMotion) -> void:
	yaw   -= event.relative.x * mouse_sensitivity
	yaw = clamp(yaw, -max_freelook_yaw, max_freelook_yaw)
	pitch -= event.relative.y * mouse_sensitivity
	pitch  = clamp(pitch, min_pitch, max_pitch)
	
	rotation_degrees.y = yaw
	camera_pivot.rotation_degrees.x = pitch
	
func _handle_mouse_look(event: InputEventMouseMotion) -> void:
	yaw   -= event.relative.x * mouse_sensitivity
	pitch -= event.relative.y * mouse_sensitivity
	pitch  = clamp(pitch, min_pitch, max_pitch)

	if player:
		player.rotation_degrees.y = yaw
	camera_pivot.rotation_degrees.x = pitch

func _handle_lean(delta: float) -> void:
	rotation_degrees.z = lerp(
		rotation_degrees.z,
		_target_lean_rotation.z,
		delta * lean_speed_lerp
	)

func _handle_headbob(delta: float, is_sprinting: bool, horizontal_speed: float, on_floor: bool) -> void:
	if not enable_headbob:
		return

	var remote := camera.get_node_or_null("RemoteTransform3D") as RemoteTransform3D
	if not remote:
		return

	if not on_floor or horizontal_speed < 0.1:
		bob_intensity = lerp(bob_intensity, 0.0, delta * bob_lerp_speed)
		bob_timer     = 0.0
		return

	var speed_factor := (horizontal_speed / 6.0) * 2.0   # normalised against default sprint speed
	if is_sprinting:
		speed_factor *= bob_sprint_multiplier

	bob_intensity = lerp(bob_intensity, speed_factor, delta * bob_lerp_speed)
	bob_timer    += delta * bob_frequency * bob_intensity

	var bob_x      := sin(bob_timer * 0.5) * bob_sway   * bob_intensity
	var bob_y      := sin(bob_timer)       * bob_height  * bob_intensity

	var target_pos := _base_remote_pos + Vector3(bob_x, bob_y, 0.0)

	remote.position.x = lerp(remote.position.x, target_pos.x, delta * bob_lerp_speed)
	remote.position.y = lerp(remote.position.y, target_pos.y, delta * bob_lerp_speed)

	# Notify PlayerController that a footstep moment has been reached
	var step_threshold := 0.9
	if last_bob_value < step_threshold and bob_timer > step_threshold:
		bob_step.emit()

	last_bob_value = fmod(bob_timer, TAU)
