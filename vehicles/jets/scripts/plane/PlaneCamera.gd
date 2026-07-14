extends Node3D
class_name PlaneCamera

#============================================================================
# NODE REFERENCES
#============================================================================
@export var plane_controller: PlaneController
@export var yaw_pivot: Node3D
@export var pitch_pivot: Node3D
@export var camera_node: Camera3D

#============================================================================
# BASE CAMERA
#============================================================================
@export var camera_offset: Vector3 = Vector3(0, 2, -5)
@export var look_angle: Vector2 = Vector2(180, 80)

#============================================================================
# CAMERA FEEL
#============================================================================
@export var movement_scale: float = 0.1
@export var look_alpha: float = 0.15
@export var movement_alpha: float = 0.1

#============================================================================
# VELOCITY INERTIA
#============================================================================
@export var velocity_lag_scale: float = 0.002
@export var velocity_lag_smooth: float = 5.0
var velocity_lag: Vector3 = Vector3.ZERO

@export var accel_lag_scale: float = 0.0005
@export var accel_lag_smooth: float = 8.0
var accel_lag: Vector3 = Vector3.ZERO
var prev_velocity: Vector3 = Vector3.ZERO

#============================================================================
# G-FORCE VISUAL SYSTEM
#============================================================================
@export var g_blackout_start: float = 3.5
@export var g_blackout_full: float = 7.0
@export var g_recovery_speed: float = 1.5
@export var g_build_speed: float = 2.5

var g_blackout: float = 0.0

@export var blackout_rect: ColorRect
@export var vignette: ColorRect

# optional: stronger response curve control
@export var vignette_strength: float = 1.2

#============================================================================
# INPUT
#============================================================================
@export var mouse_sensitivity: float = 0.05
@export var freelook_multiplier: float = 3.0
@export var freelook_action: StringName = "freelook_modifier"

#============================================================================
# AUTO RESET
#============================================================================
@export var auto_reset_enabled: bool = true
@export var reset_delay: float = 3.0
@export var reset_speed: float = 5.0

#============================================================================
# INTERNAL STATE
#============================================================================
var look: Vector2 = Vector2.ZERO
var look_average: Vector2 = Vector2.ZERO
var av_average: Vector3 = Vector3.ZERO

var reset_timer: float = 0.0
var is_freelooking: bool = false
var vignette_material: ShaderMaterial

#============================================================================
# READY
#============================================================================
func _ready() -> void:
	if !yaw_pivot or !pitch_pivot or !camera_node:
		push_error("PlaneCamera requires YawPivot > PitchPivot > Camera3D hierarchy")
		return

	camera_node.rotation_degrees = Vector3.ZERO
	if vignette and vignette.material is ShaderMaterial:
		vignette_material = (vignette.material as ShaderMaterial).duplicate() as ShaderMaterial
		vignette.material = vignette_material
		vignette_material.set_shader_parameter("g_intensity", 0.0)
		vignette.visible = false

#============================================================================
# SET PLANE
#============================================================================
func set_plane(p: PlaneController) -> void:
	plane_controller = p

#============================================================================
# INPUT
#============================================================================
func _input(event: InputEvent) -> void:
	if !plane_controller:
		return

	if event is InputEventMouseMotion:
		is_freelooking = Input.is_action_pressed(freelook_action)

		if is_freelooking:
			reset_timer = 0.0

			var sensitivity: float = mouse_sensitivity
			if plane_controller.dead:
				sensitivity *= 50.0
			else:
				sensitivity *= freelook_multiplier

			look.x += -event.relative.x * sensitivity
			look.y += -event.relative.y * sensitivity

#============================================================================
# MAIN LOOP
#============================================================================
func _process(delta: float) -> void:
	if !plane_controller:
		return

	update_auto_reset(delta)
	update_input(delta)
	update_rotation(delta)
	update_inertia(delta)
	update_g_effects(delta)

	yaw_pivot.position = Vector3.ZERO
	pitch_pivot.position = Vector3.ZERO
	camera_node.rotation = Vector3.ZERO

#============================================================================
# INPUT + CLAMP
#============================================================================
func update_input(delta: float) -> void:
	look.x = wrapf(look.x, -180.0, 180.0)
	look.y = clamp(look.y, -look_angle.y, look_angle.y)

	look_average = look_average.lerp(look, look_alpha)

#============================================================================
# AUTO RESET
#============================================================================
func update_auto_reset(delta: float) -> void:
	if !auto_reset_enabled:
		return

	if is_freelooking:
		reset_timer = 0.0
		return

	reset_timer += delta

	if reset_timer >= reset_delay:
		look = look.lerp(Vector2.ZERO, reset_speed * delta)

#============================================================================
# ROTATION + SWAY
#============================================================================
func update_rotation(delta: float) -> void:
	var av: Vector3 = plane_controller.local_angular_velocity
	av.z = -av.z

	av_average = av_average.lerp(av, movement_alpha)

	yaw_pivot.rotation_degrees.y = look_average.x
	pitch_pivot.rotation_degrees.x = look_average.y

	var sway: Vector3 = Vector3(
		-av_average.x * movement_scale,
		-av_average.y * movement_scale,
		av_average.z * movement_scale
	)

	yaw_pivot.rotation_degrees += sway

#============================================================================
# INERTIA
#============================================================================
func update_inertia(delta: float) -> void:
	var world_velocity: Vector3 = plane_controller.linear_velocity

	var inv_basis: Basis = plane_controller.global_transform.basis.inverse()
	var local_velocity: Vector3 = inv_basis * world_velocity

	var target_vel: Vector3 = -local_velocity * velocity_lag_scale
	velocity_lag = velocity_lag.lerp(target_vel, velocity_lag_smooth * delta)

	var accel: Vector3 = (world_velocity - prev_velocity) / max(delta, 0.0001)
	prev_velocity = world_velocity

	var local_accel: Vector3 = inv_basis * accel
	var target_accel: Vector3 = -local_accel * accel_lag_scale

	accel_lag = accel_lag.lerp(target_accel, accel_lag_smooth * delta)

	camera_node.position = camera_offset + velocity_lag + accel_lag

#============================================================================
# G-FORCE EFFECTS
#============================================================================
func update_g_effects(delta: float) -> void:

	# Positive pilot load factor from PlaneController, not raw velocity delta.
	var g_mag: float = plane_controller.g_force_g

	var excess: float = clamp(
		(g_mag - g_blackout_start) /
		(g_blackout_full - g_blackout_start),
		0.0,
		1.0
	)
	excess = max(excess, plane_controller.pilot_blackout_progress)
	if plane_controller.pilot_blackout:
		excess = 1.0

	var rate: float = g_build_speed
	if excess < g_blackout:
		rate = g_recovery_speed

	g_blackout = lerp(g_blackout, excess, rate * delta)

	# BLACKOUT
	if blackout_rect:
		var c: Color = blackout_rect.modulate
		c.a = g_blackout
		blackout_rect.modulate = c

	# VIGNETTE
	if vignette:
		if g_blackout <= 0.001:
			vignette.visible = false
		else:
			vignette.visible = true
		if vignette_material:
			var shader_intensity: float = clamp(g_blackout * vignette_strength, 0.0, 1.0)
			vignette_material.set_shader_parameter("g_intensity", shader_intensity)
