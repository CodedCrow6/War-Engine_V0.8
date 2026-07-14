class_name WeaponProceduralAnimator
extends Node3D

enum WeaponType { RIFLE, HANDGUN, HEAVY }

@export var player: CharacterBody3D
@export var weapon_type: WeaponType = WeaponType.RIFLE

# --- Speed Thresholds ---
@export var walk_speed_threshold: float = 1.5
@export var run_speed_threshold: float = 5.0
@export var transition_speed: float = 10.0

# --- Walk Bob (subtle, grounded) ---
@export var walk_bob_freq: float = 9.0
@export var walk_bob_amp: Vector3 = Vector3(0.004, 0.01, 0.002)
@export var walk_rot_amp: Vector3 = Vector3(0.008, 0.005, 0.008)

# --- Run Animation (aggressive, retracted) ---
@export var run_bob_freq: float = 13.0
@export var run_bob_amp: Vector3 = Vector3(0.015, 0.025, 0.006)
@export var run_rot_amp: Vector3 = Vector3(0.04, 0.025, 0.05)
@export var run_bob_phase: float = PI * 0.5  # Creates circular/diagonal motion

# --- Run Retraction (pulled toward body) ---
# Rifle: low-ready across chest, barrel slightly up, stock tucked
@export var rifle_retract_pos: Vector3 = Vector3(0.0, -0.06, 0.14)
@export var rifle_retract_rot: Vector3 = Vector3(0.08, 0.0, 0.04)

# Handgun: pulled in tight to chest, barrel angled up more
@export var handgun_retract_pos: Vector3 = Vector3(0.0, 0.02, 0.1)
@export var handgun_retract_rot: Vector3 = Vector3(0.2, 0.0, 0.0)

# Heavy: pulled in close, minimal bob
@export var heavy_retract_pos: Vector3 = Vector3(0.0, -0.04, 0.12)
@export var heavy_retract_rot: Vector3 = Vector3(0.05, 0.0, 0.02)

@export var base_pos: Vector3 = Vector3(0.0,-0.061,-0.200)

var _time: float = 0.0
var _current_pos: Vector3 = Vector3.ZERO
var _current_rot: Vector3 = Vector3.ZERO
var _target_pos: Vector3 = Vector3.ZERO
var _target_rot: Vector3 = Vector3.ZERO
var _run_blend: float = 0.0  # 0 = no run, 1 = full run

func _ready() -> void:
	_current_pos = base_pos
	position = _current_pos

func _physics_process(delta: float) -> void:
	if not player:
		return
	
	_time += delta
	
	var velocity := player.velocity
	velocity.y = 0.0
	var speed := velocity.length()
	
	var is_running := speed > run_speed_threshold
	var is_walking := speed > walk_speed_threshold and not is_running
	
	# Compute target offsets based on state
	if is_running:
		_compute_run(speed)
	elif is_walking:
		_compute_walk(speed)
	else:
		_compute_idle()
	
	# Smoothly blend states (critical for looking good)
	var target_blend := 1.0 if is_running else 0.0
	_run_blend = lerpf(_run_blend, target_blend, delta * transition_speed)
	
	_current_pos = _current_pos.lerp(_target_pos, delta * transition_speed)
	_current_rot = _current_rot.lerp(_target_rot, delta * transition_speed)
	
	# Apply to this node (WeaponAnimOffset)
	position = _current_pos
	rotation = _current_rot


func _compute_walk(speed: float) -> void:
	var t := _time * walk_bob_freq
	var intensity := clampf(speed / run_speed_threshold, 0.0, 1.0)
	
	# Multi-frequency sine waves prevent the "robotic" single-sine look
	# Primary bob + a second harmonic for "foot impact" sharpness
	var x := sin(t) * walk_bob_amp.x * intensity
	var y := sin(t * 2.0) * walk_bob_amp.y * intensity + sin(t * 4.0) * walk_bob_amp.y * 0.25 * intensity
	var z := sin(t * 0.5 + 1.0) * walk_bob_amp.z * intensity
	
	_target_pos = Vector3(x, y, z)
	
	# Subtle swaying rotations
	var rx := sin(t * 0.6) * walk_rot_amp.x * intensity
	var ry := sin(t * 0.4) * walk_rot_amp.y * intensity
	var rz := sin(t * 0.8) * walk_rot_amp.z * intensity
	_target_rot = Vector3(rx, ry, rz)


func _compute_run(speed: float) -> void:
	var t := _time * run_bob_freq
	var intensity := clampf((speed - run_speed_threshold) / 3.0, 0.0, 1.0)
	
	# Get profile for current weapon type
	var retract_pos: Vector3
	var retract_rot: Vector3
	var bob_amp: Vector3
	
	match weapon_type:
		WeaponType.RIFLE:
			retract_pos = rifle_retract_pos
			retract_rot = rifle_retract_rot
			bob_amp = run_bob_amp
		WeaponType.HANDGUN:
			retract_pos = handgun_retract_pos
			retract_rot = handgun_retract_rot
			bob_amp = run_bob_amp * 0.8  # Handguns bob slightly less violently
		WeaponType.HEAVY:
			retract_pos = heavy_retract_pos
			retract_rot = heavy_retract_rot
			bob_amp = run_bob_amp * 0.6  # Heavy weapons are more stable
	
	# --- The key "realistic run" math ---
	# Circular/elliptical bob: phase offset between X and Y creates diagonal motion
	# This mimics the way your arms pump across your body when sprinting with a rifle
	var x := sin(t) * bob_amp.x * intensity
	var y := sin(t + run_bob_phase) * bob_amp.y * intensity + sin(t * 2.0 + run_bob_phase) * bob_amp.y * 0.2 * intensity
	var z := sin(t * 0.7) * bob_amp.z * intensity
	
	# Blend in the retraction offset (pulled toward body)
	_target_pos = Vector3(x, y, z) + retract_pos * intensity
	
	# Rotation: weapon tilts and sways as you run
	# rx = pitch (barrel up/down), rz = roll (side-to-side tilt), ry = yaw (twist)
	var rx := retract_rot.x + sin(t * 0.9) * run_rot_amp.x * intensity
	var ry := retract_rot.y + sin(t * 0.6) * run_rot_amp.y * intensity
	var rz := retract_rot.z + sin(t * 1.2) * run_rot_amp.z * intensity
	
	_target_rot = Vector3(rx, ry, rz)


func _compute_idle() -> void:
	# Very subtle breathing motion so the weapon doesn't feel frozen
	var t := _time * 1.5
	_target_pos = Vector3(0.0, sin(t) * 0.0015, 0.0)
	_target_rot = Vector3.ZERO
