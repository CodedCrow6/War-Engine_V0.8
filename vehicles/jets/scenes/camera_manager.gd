class_name CameraManager
extends Node3D

@export var pitch_pivot: Node3D
@export var camera: Camera3D
@export var parent: CharacterBody3D

@export var mouse_sensitivity: float = 0.1
@export var max_fov: float = 60.0 # Note: Typically max_fov should be higher than base_fov for speed effects. 
								  # If you want FOV to *decrease* when moving fast (tunnel vision), keep as is.
								  # If you want FOV to *increase* (standard speed effect), swap these values or adjust logic below.
@export var base_fov: float = 75.0
@export var fov_speed_factor: float = 0.1 # How much FOV changes per unit of velocity
@export var fov_lerp_speed: float = 5.0   # How quickly the FOV transitions

@export_category("Head Bobbing")
@export var enable_head_bob: bool = true
@export var walk_speed_ref: float = 3.0 # Reference speed for normalization (match PlayerController.walk_speed)
@export var bob_intensity: float = 0.08 # Base vertical displacement
@export var bob_frequency: float = 12.0 # Base cycles per second
@export var tps_bob_multiplier: float = 0.3 # TPS bob is usually subtler

var bob_timer: float = 0.0

func _ready() -> void:
	camera.fov = base_fov
	 
func handle_mouse_input(event: InputEventMouseMotion) -> void:
	# Clamp pitch to avoid flipping
	pitch_pivot.rotate_x(deg_to_rad(-event.relative.y * mouse_sensitivity)) 
	pitch_pivot.rotation.x = clamp(pitch_pivot.rotation.x, deg_to_rad(-89), deg_to_rad(89))
	
	parent.rotate_y(deg_to_rad(-event.relative.x * mouse_sensitivity))
	
func update_camera(delta: float) -> void:
	if not parent:
		return
		
	var velocity = parent.get_current_velocity()
	var speed = velocity.length()
	
	# Calculate target FOV based on speed
	# Example: Base FOV + (Speed * Factor)
	# If you want standard "speed up = wider view", ensure max_fov > base_fov
	var target_fov = base_fov + (speed * fov_speed_factor)
	
	# Clamp the target FOV between reasonable limits
	target_fov = clamp(target_fov, min(base_fov, max_fov), max(base_fov, max_fov))
	
	# Smoothly interpolate current FOV to target FOV
	camera.fov = lerp(camera.fov, target_fov, fov_lerp_speed * delta)

func _update_head_bob(delta: float) -> void:
	# 1. Get actual horizontal movement speed
	var velocity_xz = Vector2(parent.velocity.x, parent.velocity.z)
	var current_moving_speed = velocity_xz.length()
	
	# 2. Get the player's current target max speed (from PlayerController)
	# This variable changes based on stance (walk/run/crouch/prone)
	var target_max_speed = parent.speed
	
	# 3. Determine if we should bob
	var is_moving = current_moving_speed > 0.1
	var is_on_floor = parent.is_on_floor()
	
	if is_moving and is_on_floor:
		# Calculate effort ratio (how close are we to our max speed?)
		var effort_ratio = current_moving_speed / target_max_speed if target_max_speed > 0 else 0
		
		# Stance modifiers for bob intensity
		var stance_modifier = 1.0
		if parent.is_crouching:
			stance_modifier = 0.4 # Smoother when crouching
		elif parent.is_prone:
			stance_modifier = 0.1 # Very smooth when prone
			
		# Calculate Final Parameters using parent.speed
		# Frequency: Increases with effort
		var current_freq = bob_frequency * (0.5 + (effort_ratio * 0.5))
		
		# Intensity: Scales with both effort AND the target speed (sprinting bobs more than walking)
		var speed_factor = target_max_speed / walk_speed_ref
		var current_intensity = bob_intensity * effort_ratio * stance_modifier * speed_factor
		
		# Increment timer
		bob_timer += delta * current_freq
		
		# Calculate Bob Offset
		var bob_y = sin(bob_timer) * current_intensity
		var bob_x = cos(bob_timer * 0.5) * (current_intensity * 0.5) # Side-to-side sway
		
		# Apply to FPS Camera
		pitch_pivot.position.y = bob_y
		pitch_pivot.rotation.z = -bob_x * 0.5 # Slight roll
