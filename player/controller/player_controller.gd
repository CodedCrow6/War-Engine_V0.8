class_name PlayerController
extends CharacterBody3D

signal jumped
signal landed
signal crouch_changed(crouching: bool)
signal damage_taken()

# ══════════════════════════════════════════════════════════════════════════════
# Configuration
# ══════════════════════════════════════════════════════════════════════════════

@export_category("Movement")
@export var walk_speed: float = 2.50
@export var sprint_speed: float = 6.0
@export var crouch_speed: float = 1.5
@export var acceleration: float = 12.0
@export var air_acceleration: float  = 4.0
@export var jump_velocity: float = 3.5
@export var gravity_multiplier: float = 1.0

@export_category("Crouching")
@export var standing_height: float = 1.8
@export var crouching_height: float  = 1.1
@export var crouch_speed_lerp: float = 8.0

@export_category("Node References")
@export var camera_manager: PlayerCameraManager
@export var weapon_manager: WeaponManager
@export var collision: CollisionShape3D
@export var audio_manager: Node3D
@export var hud: Control
@export var hitbox_manager: HitboxManager
@export var model_manager: ModelManager

@export_category("Debugging and Logging")
@export var enable_logging: bool = false
@export var enable_debugging: bool = false

# ══════════════════════════════════════════════════════════════════════════════
# Runtime State
# ══════════════════════════════════════════════════════════════════════════════

@onready var vitals_manager: Node = $VitalsManager

var is_alive: bool = true
var is_sprinting: bool = false
var is_crouching: bool = false

var input_direction: Vector2
var move_direction: Vector3
var current_speed: float = 0.0
var was_on_floor: bool = false

# ══════════════════════════════════════════════════════════════════════════════
# Lifecycle
# ══════════════════════════════════════════════════════════════════════════════

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if vitals_manager:
		#vitals_manager.health_changed.connect(take_damage)
		vitals_manager.died.connect(die)

	if enable_debugging:
		DebugPanel.register_var("Velocity",         Callable(self, "get_velocity"))
		DebugPanel.register_var("Grounded",         func(): return is_on_floor())
		DebugPanel.register_var("Mouse Velocity",   func(): return Input.get_last_mouse_velocity())
		DebugPanel.register_var("Global Position",  func(): return global_position)
		DebugPanel.register_var("Global Transform", func(): return global_transform.basis)
		DebugPanel.register_var("Engine Delta",     func(): return get_process_delta_time())

# ══════════════════════════════════════════════════════════════════════════════
# Input
# ══════════════════════════════════════════════════════════════════════════════

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("escape"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# Lean direction forwarded to WeaponManager
	if Input.is_action_pressed("lean_left"):
		weapon_manager.is_leaning_left = true
	elif Input.is_action_pressed("lean_right"):
		weapon_manager.is_leaning_left = false
	else:
		weapon_manager.is_leaning_left = false

# ══════════════════════════════════════════════════════════════════════════════
# Physics
# ══════════════════════════════════════════════════════════════════════════════

func _physics_process(delta: float) -> void:
	_handle_gravity(delta)
	_handle_input()
	_handle_crouch(delta)
	_handle_movement(delta)
	_handle_jump()
	move_and_slide()
	_check_landing()

	# Camera update runs after movement so it always has this frame's velocity
	if camera_manager:
		camera_manager.update(delta, is_sprinting, get_horizontal_speed(), is_on_floor())
		camera_manager.set_aim(weapon_manager.is_aiming)

# ══════════════════════════════════════════════════════════════════════════════
# Internal: Movement
# ══════════════════════════════════════════════════════════════════════════════

func _handle_input() -> void:
	input_direction = Input.get_vector(
		"move_left", "move_right", "move_forward", "move_backward"
	)
	is_sprinting = Input.is_action_pressed("sprint") \
		and not is_crouching \
		and input_direction.y < 0.0

func _handle_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * gravity_multiplier * delta

func _handle_jump() -> void:
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity
		jumped.emit()

func _handle_movement(delta: float) -> void:
	move_direction = (
		transform.basis * Vector3(input_direction.x, 0.0, input_direction.y)
	).normalized()

	if is_crouching:
		current_speed = crouch_speed
	elif is_sprinting:
		current_speed = sprint_speed
	else:
		current_speed = walk_speed

	var accel := acceleration if is_on_floor() else air_acceleration
	var target_velocity := move_direction * current_speed

	velocity.x = move_toward(velocity.x, target_velocity.x, accel * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, accel * delta)

func _handle_crouch(delta: float) -> void:
	if Input.is_action_just_pressed("crouch"):
		is_crouching = !is_crouching
		crouch_changed.emit(is_crouching)

	var target_height := crouching_height if is_crouching else standing_height
	var shape := collision.shape

	if shape is CapsuleShape3D:
		shape.height = move_toward(shape.height, target_height, crouch_speed_lerp * delta)
		# Camera rides the collision capsule height
		camera_manager.position.y = shape.height

func _check_landing() -> void:
	if is_on_floor() and not was_on_floor:
		landed.emit()
	was_on_floor = is_on_floor()

# ══════════════════════════════════════════════════════════════════════════════
# Vitals callbacks
# ══════════════════════════════════════════════════════════════════════════════

func take_damage(value: float) -> void:
	damage_taken.emit(value)

func die() -> void:
	is_alive = false

# ══════════════════════════════════════════════════════════════════════════════
# Public helpers
# ══════════════════════════════════════════════════════════════════════════════

func get_move_direction() -> Vector3:
	return move_direction

func get_horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()

func _get_velocity() -> Vector3:
	return velocity

func get_state() -> Dictionary:
	var dict: Dictionary = {}
	dict["velocity"] = velocity
	dict["is_on_floor"] = is_on_floor()
	return dict
