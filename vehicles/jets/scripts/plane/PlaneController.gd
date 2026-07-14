extends RigidBody3D

class_name PlaneController

# ===========================================================================
# VFX SETUP
# ===========================================================================
@export var vfx_manager: VFXManager
@export var plane_camera: PlaneCamera

# ===========================================================================
# START UP AND AUDIO
# ===========================================================================
@export var engine_spool_time: float = 7.0

# ============================================================================
# HEALTH & THRUST PARAMETERS
# ============================================================================
@export var max_health: float = 100.0
@export var health: float = 100.0
@export var max_thrust: float = 1000.0
@export var throttle_speed: float = 1.0
@export var g_limit: float = 9.0
@export var g_limit_pitch: float = 6.0
@export var pilot_blackout_g_threshold: float = 7.0
@export var pilot_blackout_seconds_to_loss: float = 2.0
@export var pilot_blackout_recovery_g_threshold: float = 2.5
@export var pilot_blackout_recovery_seconds: float = 4.0

# ============================================================================
# AERODYNAMIC LIFT PARAMETERS
# ============================================================================
@export var lift_power: float = 1.0
@export var lift_aoa_curve: Curve
@export var induced_drag: float = 0.1
@export var induced_drag_curve: Curve
@export var rudder_power: float = 0.5
@export var rudder_aoa_curve: Curve
@export var rudder_induced_drag_curve: Curve
@export var flaps_lift_power: float = 0.2
@export var flaps_aoa_bias: float = 5.0
@export var flaps_drag: float = 0.1
@export var flaps_retract_speed: float = 50.0

# ============================================================================
# STEERING & CONTROL AUTHORITY
# ============================================================================
@export var center_of_mass_offset: Vector3 = Vector3.ZERO
@export var turn_speed: Vector3 = Vector3(45, 45, 45)
@export var turn_acceleration: Vector3 = Vector3(90, 90, 90)
@export var steering_curve: Curve

# ============================================================================
# DRAG COEFFICIENT CURVES
# ============================================================================
@export var drag_forward: Curve
@export var drag_back: Curve
@export var drag_left: Curve
@export var drag_right: Curve
@export var drag_top: Curve
@export var drag_bottom: Curve
@export var angular_drag: Vector3 = Vector3.ONE
@export var airbrake_drag: float = 0.5

# ============================================================================
# MISC SYSTEMS
# ============================================================================
@export var landing_gear_nodes: Array[CollisionShape3D] = []
@export var graphics: Array[Node3D] = []
@export var damage_effect: Node3D
@export var death_effect: Node3D
@export var initial_speed: float = 50.0
@export var radar_altimeter_max_distance: float = 1000.0
@export var radar_alt_mask: int = 1
@export var radar_alt_grounded_threshold: float = 2.0
@export var start_engine_on: bool = false

# ============================================================================
# INTERNAL STATE VARIABLES
# ============================================================================
var animation: PlaneAnimation
var crashed: bool = false
var throttle_input: float = 0.0
var control_input: Vector3 = Vector3.ZERO
var radar_alt: float = 0.0
var last_velocity: Vector3 = Vector3.ZERO

var dead: bool = false
var throttle: float = 0.0
var effective_input: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var g_force: Vector3 = Vector3.ZERO
var local_velocity: Vector3 = Vector3.ZERO
var local_g_force: Vector3 = Vector3.ZERO
var load_force: Vector3 = Vector3.ZERO
var local_load_force: Vector3 = Vector3.ZERO
var local_turn_load_force: Vector3 = Vector3.ZERO
var local_load_g: float = 1.0
var local_angular_velocity: Vector3 = Vector3.ZERO
var pitch_yaw_roll: Vector3 = Vector3.ZERO
var angle_of_attack: float = 0.0
var angle_of_attack_yaw: float = 0.0
var airbrake_deployed: bool = false
var flaps_deployed: bool = false

var engine_on: bool = true
var spool_progress: float = 0.0
var _spool_timer: float = 0.0
var is_spooling: bool = false

# Gforce Blackout
var g_force_magnitude: float = 0.0
var g_force_g: float = 0.0
var pilot_blackout: bool = false
var pilot_blackout_progress: float = 0.0
var _pilot_blackout_timer: float = 0.0
var _pilot_blackout_recovery_timer: float = 0.0
const STANDARD_GRAVITY: float = 9.80665

# Debug timing
var _debug_print_timer: float = 0.0
const DEBUG_PRINT_INTERVAL: float = 0.5 

# Weapon Controller Reference
var weapon_controller: PlaneWeaponController
var is_occupied: bool = false

# ============================================================================
# INITIALIZATION
# ============================================================================
func _ready():
	animation = get_node_or_null("PlaneAnimation") as PlaneAnimation
	weapon_controller = get_node_or_null("PlaneWeaponController") as PlaneWeaponController
	
	print("[DEBUG] === PLANECOntroller._ready() ===")
	print("[DEBUG]   max_thrust = ", max_thrust)
	print("[DEBUG]   mass = ", mass)
	print("[DEBUG]   thrust_to_weight_ratio = ", max_thrust / (mass * 9.81))
	print("[DEBUG]   initial_speed = ", initial_speed)
	print("[DEBUG]   start_engine_on = ", start_engine_on)
	print("[DEBUG]   lift_power = ", lift_power)
	print("[DEBUG]   linear_damp = ", linear_damp)
	print("[DEBUG]   angular_damp = ", angular_damp)
	print("[DEBUG]   gravity_scale = ", gravity_scale)
	
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = center_of_mass_offset
	
	# Godot Forward is -Z
	linear_velocity = transform.basis * Vector3(0, 0, -initial_speed)
	print("[DEBUG]   Initial linear_velocity set to: ", linear_velocity)
	
	if !start_engine_on:
		engine_on = false
		is_spooling = false
		print("[DEBUG]   Engine starting OFF (cold start)")
	else:
		engine_on = true
		spool_progress = 1.0
		print("[DEBUG]   Engine starting ON")

# ============================================================================
# ENGINE CONTROL
# ============================================================================
func toggle_engine():
	print("[DEBUG] toggle_engine() | dead=", dead, " | engine_on=", engine_on, " | is_spooling=", is_spooling)
	if dead: return
	
	if engine_on:
		engine_on = false
		throttle_input = 0.0
		throttle = 0.0
		spool_progress = 0.0
		is_spooling = false
		print("[DEBUG]   Engine SHUT DOWN")
		if vfx_manager:
			vfx_manager.show_thruster_fx(false)
		return
	
	if !engine_on and !is_spooling:
		is_spooling = true
		_spool_timer = 0.0
		spool_progress = 0.0
		print("[DEBUG]   Engine SPOOLING STARTED (", engine_spool_time, "s)")

# ============================================================================
# INPUT INTERFACE
# ============================================================================
func set_throttle_input(input: float):
	if dead: return
	throttle_input = input
	if abs(input) > 0.01:
		print("[DEBUG] set_throttle_input(", input, ") | engine_on=", engine_on, " | is_spooling=", is_spooling)

func set_control_input(input: Vector3):
	if dead: return
	if pilot_blackout:
		control_input = Vector3.ZERO
		effective_input = Vector3.ZERO
		return
	if input.length() > 1.0:
		input = input.normalized()
	control_input = input
	if input.length_squared() > 0.01:
		print("[DEBUG] set_control_input(", input, ") | engine_on=", engine_on)

func set_cannon_input(input: bool):
	if dead: return
	if pilot_blackout:
		input = false
	if weapon_controller:
		weapon_controller.set_cannon_input(input)

func toggle_flaps():
	if local_velocity.z < flaps_retract_speed:
		flaps_deployed = !flaps_deployed
		update_landing_gear_visibility()
		print("[DEBUG] toggle_flaps() -> deployed=", flaps_deployed)

# ============================================================================
# DAMAGE & DEATH
# ============================================================================
func apply_damage(damage: float):
	health = clamp(health - damage, 0, max_health)
	if health <= max_health * 0.5 and health > 0:
		if damage_effect: damage_effect.emit(true)
	else:
		if damage_effect: damage_effect.emit(false)
		
	if health == 0 and max_health != 0 and !dead:
		die()

func die():
	print("[DEBUG] *** DIE() CALLED ***")
	throttle_input = 0
	throttle = 0
	dead = true
	if weapon_controller:
		weapon_controller.cannon_firing = false
	if death_effect: 
		death_effect.emit(true)
		death_effect.visible = true

func update_landing_gear_visibility():
	for lg in landing_gear_nodes:
		lg.disabled = !flaps_deployed

# ============================================================================
# MAIN PHYSICS LOOP
# ============================================================================
func _physics_process(delta: float):
	_debug_print_timer += delta
	
	# Periodic debug summary
	if _debug_print_timer >= DEBUG_PRINT_INTERVAL:
		_debug_print_timer = 0.0
		print("[SUMMARY] engine_on=", engine_on, 
			  " | is_spooling=", is_spooling, 
			  " | spool=", "%.2f" % spool_progress,
			  " | throttle=", "%.2f" % throttle, 
			  " | throttle_input=", "%.2f" % throttle_input,
			  " | WORLD_vel=", "%.1f" % linear_velocity.length(), " m/s",
			  " | LOCAL_z=", "%.1f" % local_velocity.z, " m/s",
			  " | altitude=", "%.1f" % radar_alt, " m",
			  " | dead=", dead, " | crashed=", crashed,
			  " | control=", control_input,
			  " | ang_vel=", "%.2f" % angular_velocity.length(), " rad/s",
			  " | frozen=", freeze)
	
	# 1. Calculate State FIRST
	calculate_state(delta)
	calculate_g_force(delta)
	update_pilot_blackout(delta)
	update_flaps()
	update_throttle(delta)
	
	# 2. Handle Engine Spooling
	if is_spooling:
		_spool_timer += delta
		spool_progress = clamp(_spool_timer / engine_spool_time, 0.0, 1.0)
		
		if spool_progress >= 1.0:
			if vfx_manager && vfx_manager.has_method("show_thruster_fx"):
				vfx_manager.show_thruster_fx(true)
			engine_on = true
			is_spooling = false
			spool_progress = 1.0
			print("[DEBUG] *** ENGINE FULLY SPOOLED ***")
	
	# 3. Apply Forces
	if !dead:
		if engine_on:
			update_thrust(delta)
			update_lift(delta)
			update_steering(delta)
		else:
			update_drag(delta)
			update_angular_drag()
	else:
		if !crashed and linear_velocity.length_squared() > 1:
			var up_vec: Vector3 = transform.basis.y
			var forward_vec: Vector3 = linear_velocity.normalized()
			transform.basis = Basis.looking_at(forward_vec, up_vec)
			
		update_drag(delta)
		update_angular_drag()
	
	# 4. Post-physics recalculation
	calculate_state(delta)
	
	if engine_on and !dead:
		if weapon_controller:
			weapon_controller.update_weapons(delta)
		
	update_radar_altimeter()

# ============================================================================
# THROTTLE & FLAPS
# ============================================================================
func update_throttle(delta: float):
	var target: float = 0.0
	if throttle_input > 0: target = 1.0
	
	var old_throttle = throttle
	throttle = Utilities.move_to(throttle, target, throttle_speed * abs(throttle_input), delta)
	airbrake_deployed = (throttle == 0 and throttle_input == -1)
	
	if abs(throttle - old_throttle) > 0.01:
		print("[DEBUG] throttle: ", "%.2f" % old_throttle, " -> ", "%.2f" % throttle, 
			  " | input=", "%.2f" % throttle_input)

func update_flaps():
	if local_velocity.z > flaps_retract_speed:
		flaps_deployed = false
		update_landing_gear_visibility()

# ============================================================================
# STATE CALCULATION (Coordinate System Fix)
# ============================================================================
func calculate_angle_of_attack():
	if local_velocity.length_squared() < 0.1:
		angle_of_attack = 0
		angle_of_attack_yaw = 0
		return
		
	angle_of_attack = atan2(local_velocity.y, local_velocity.z)
	angle_of_attack_yaw = atan2(local_velocity.x, local_velocity.z)

func calculate_pitch_yaw_roll():
	var euler: Vector3 = transform.basis.get_euler(EULER_ORDER_YXZ)
	euler.x = rad_to_deg(euler.x)
	euler.y = rad_to_deg(euler.y)
	euler.z = rad_to_deg(euler.z)
	
	euler.x = Utilities.map_angle_to_180(euler.x)
	euler.y = Utilities.map_angle_to_180(euler.y)
	euler.z = Utilities.map_angle_to_180(euler.z)
	
	pitch_yaw_roll = Vector3(-euler.x, euler.y, -euler.z)

func calculate_g_force(delta: float):
	var inv_rotation: Basis = transform.basis.inverse()
	var acceleration: Vector3 = (velocity - last_velocity) / max(delta, 0.0001)
	var gravity_acceleration: Vector3 = get_world_gravity()
	var local_gravity_compensation: Vector3 = inv_rotation * -gravity_acceleration

	g_force = acceleration
	local_g_force = inv_rotation * acceleration

	# Pilot/airframe load factor is specific force: acceleration with gravity removed.
	# The turn-rate estimate covers gameplay steering that rotates the aircraft before
	# the velocity vector fully catches up, which otherwise under-reports hard pull G.
	load_force = acceleration - gravity_acceleration
	local_load_force = inv_rotation * load_force
	local_turn_load_force = local_gravity_compensation + local_velocity.cross(local_angular_velocity)
	if abs(local_turn_load_force.y) > abs(local_load_force.y):
		local_load_force.y = local_turn_load_force.y
		load_force = transform.basis * local_load_force
	local_load_g = local_load_force.y / STANDARD_GRAVITY
	g_force_magnitude = load_force.length()
	g_force_g = max(0.0, local_load_g)

	last_velocity = velocity

func update_pilot_blackout(delta: float) -> void:
	if dead:
		pilot_blackout = false
		pilot_blackout_progress = 0.0
		_pilot_blackout_timer = 0.0
		_pilot_blackout_recovery_timer = 0.0
		return
	
	if pilot_blackout:
		control_input = Vector3.ZERO
		effective_input = Vector3.ZERO
		set_cannon_input(false)
		pilot_blackout_progress = 1.0
		
		if g_force_g <= pilot_blackout_recovery_g_threshold:
			_pilot_blackout_recovery_timer += delta
		else:
			_pilot_blackout_recovery_timer = max(0.0, _pilot_blackout_recovery_timer - delta)
		
		if _pilot_blackout_recovery_timer >= pilot_blackout_recovery_seconds:
			pilot_blackout = false
			pilot_blackout_progress = 0.0
			_pilot_blackout_timer = 0.0
			_pilot_blackout_recovery_timer = 0.0
			print("[DEBUG] PILOT BLACKOUT RECOVERED")
		return
	
	if g_force_g >= pilot_blackout_g_threshold:
		_pilot_blackout_timer += delta
	else:
		_pilot_blackout_timer = max(0.0, _pilot_blackout_timer - delta * 2.0)
	
	pilot_blackout_progress = clamp(
		_pilot_blackout_timer / max(pilot_blackout_seconds_to_loss, 0.001),
		0.0,
		1.0
	)
	
	if _pilot_blackout_timer >= pilot_blackout_seconds_to_loss:
		pilot_blackout = true
		pilot_blackout_progress = 1.0
		_pilot_blackout_recovery_timer = 0.0
		control_input = Vector3.ZERO
		effective_input = Vector3.ZERO
		set_cannon_input(false)
		print("[DEBUG] PILOT BLACKOUT STARTED | g=", "%.1f" % g_force_g)

func get_world_gravity() -> Vector3:
	var gravity_magnitude: float = float(ProjectSettings.get_setting("physics/3d/default_gravity", STANDARD_GRAVITY))
	var gravity_setting: Variant = ProjectSettings.get_setting("physics/3d/default_gravity_vector", Vector3.DOWN)
	var gravity_direction: Vector3 = gravity_setting if gravity_setting is Vector3 else Vector3.DOWN
	if gravity_direction.length_squared() < 0.0001:
		gravity_direction = Vector3.DOWN
	return gravity_direction.normalized() * gravity_magnitude
	
func calculate_state(_delta: float):
	var inv_rotation: Basis = transform.basis.inverse()
	velocity = linear_velocity
	
	# Convert world velocity to local space
	var raw_local_vel: Vector3 = inv_rotation * velocity
	
	# FIX: Invert Z so +Z = forward for aerodynamics
	local_velocity = Vector3(raw_local_vel.x, raw_local_vel.y, -raw_local_vel.z)
	
	local_angular_velocity = inv_rotation * angular_velocity
	
	calculate_angle_of_attack()
	calculate_pitch_yaw_roll()

# ============================================================================
# FORCE APPLICATION
# ============================================================================
func update_thrust(delta: float):
	var thrust_force = throttle * max_thrust
	# Godot Forward is -Z
	apply_central_force(transform.basis * Vector3(0, 0, -thrust_force))
	
	# CRITICAL DEBUG: Print every time thrust is applied
	if _debug_print_timer < delta * 2:
		print("[DEBUG] THRUST APPLIED: ", "%.0f" % thrust_force, " N | throttle=", "%.2f" % throttle, 
			  " | mass=", mass, " | expected_accel=", "%.1f" % (thrust_force / mass), " m/s²")

func update_drag(delta: float):
	var lv: Vector3 = local_velocity
	var lv2: float = lv.length_squared()
	
	var ab_drag: float = airbrake_drag if airbrake_deployed else 0.0
	var f_drag: float = flaps_drag if flaps_deployed else 0.0
	
	var coefficient: Vector3 = Utilities.scale_6(
		lv.normalized(),
		drag_right.sample(abs(lv.x)), drag_left.sample(abs(lv.x)),
		drag_top.sample(abs(lv.y)), drag_bottom.sample(abs(lv.y)),
		drag_forward.sample(abs(lv.z)) + ab_drag + f_drag,
		drag_back.sample(abs(lv.z))
	)
	
	var drag: Vector3 = coefficient.length() * lv2 * -lv.normalized()
	apply_central_force(transform.basis * drag)
	
	if _debug_print_timer < delta * 2 and lv.length() > 0.1:
		print("[DEBUG] DRAG: mag=", "%.0f" % drag.length(), " N | speed=", "%.1f" % lv.length())

func calculate_lift(angle_of_attack_rad: float, right_axis: Vector3, lift_pwr: float, aoa_crv: Curve, ind_drag_crv: Curve) -> Vector3:
	var lift_velocity: Vector3 = local_velocity - (local_velocity.dot(right_axis) * right_axis)
	var v2: float = lift_velocity.length_squared()
	
	var lift_coefficient: float = aoa_crv.sample(rad_to_deg(angle_of_attack_rad))
	var lift_force: float = v2 * lift_coefficient * lift_pwr
	
	var lift_direction: Vector3 = lift_velocity.normalized().cross(right_axis)
	var lift: Vector3 = lift_direction * lift_force
	
	var drag_force: float = lift_coefficient * lift_coefficient
	var drag_direction: Vector3 = -lift_velocity.normalized()
	var induced_d: Vector3 = drag_direction * v2 * drag_force * induced_drag * ind_drag_crv.sample(max(0, local_velocity.z))
	
	return lift + induced_d

func update_lift(delta: float):
	if local_velocity.length_squared() < 1.0: 
		return
	
	var f_lift_pwr: float = flaps_lift_power if flaps_deployed else 0.0
	var f_aoa_bias: float = deg_to_rad(flaps_aoa_bias) if flaps_deployed else 0.0
	
	var lift_force: Vector3 = calculate_lift(
		angle_of_attack + f_aoa_bias, Vector3.RIGHT,
		lift_power + f_lift_pwr,
		lift_aoa_curve,
		induced_drag_curve
	)
	
	var yaw_force: Vector3 = calculate_lift(angle_of_attack_yaw, Vector3.UP, rudder_power, rudder_aoa_curve, rudder_induced_drag_curve)
	
	apply_central_force(transform.basis * lift_force)
	apply_central_force(transform.basis * yaw_force)
	
	if _debug_print_timer < delta * 2:
		print("[DEBUG] LIFT: total=", "%.0f" % lift_force.length(), " N | AOA=", "%.1f" % rad_to_deg(angle_of_attack), 
			  "° | speed=", "%.1f" % local_velocity.z, " m/s")

func update_angular_drag():
	var av: Vector3 = local_angular_velocity
	var drag: Vector3 = av.length_squared() * -av.normalized()
	apply_torque(transform.basis * (drag * angular_drag))

# ============================================================================
# STEERING & G-LIMITING
# ============================================================================
func calculate_g_force_limit(input: Vector3) -> Vector3:
	return Utilities.scale_6(input,
		g_limit, g_limit_pitch,
		g_limit, g_limit,
		g_limit, g_limit
	) * 9.81

func calculate_g_limiter(control_in: Vector3, max_angular_vel: Vector3) -> float:
	if control_in.length() < 0.01: return 1.0
	
	var max_input: Vector3 = control_in.normalized()
	var limit: Vector3 = calculate_g_force_limit(max_input)
	var max_g: Vector3 = (max_input * max_angular_vel).cross(local_velocity)
	
	if max_g.length() > limit.length():
		var scale = limit.length() / max_g.length()
		print("[DEBUG] G-LIMITER ACTIVE: scale=", "%.2f" % scale)
		return scale
		
	return 1.0

func calculate_steering(dt: float, angular_vel: float, target_vel: float, acceleration: float) -> float:
	var error: float = target_vel - angular_vel
	var accel: float = acceleration * dt
	return clamp(error, -accel, accel)

func update_steering(delta: float):
	var speed: float = max(0, local_velocity.z)
	var steering_power: float = steering_curve.sample(speed)
	
	var max_ang_vel_deg: Vector3 = turn_speed * steering_power
	var max_ang_vel_rad: Vector3 = Vector3(
		deg_to_rad(max_ang_vel_deg.x),
		deg_to_rad(max_ang_vel_deg.y),
		deg_to_rad(max_ang_vel_deg.z)
	)
	
	var g_scale: float = calculate_g_limiter(control_input, max_ang_vel_rad)
	
	var target_av_rad: Vector3 = control_input * max_ang_vel_rad * g_scale
	
	var av_deg: Vector3 = local_angular_velocity * (180.0 / PI)
	
	var correction_deg: Vector3 = Vector3(
		calculate_steering(delta, av_deg.x, target_av_rad.x * (180.0 / PI), turn_acceleration.x * steering_power),
		calculate_steering(delta, av_deg.y, target_av_rad.y * (180.0 / PI), turn_acceleration.y * steering_power),
		calculate_steering(delta, av_deg.z, target_av_rad.z * (180.0 / PI), turn_acceleration.z * steering_power)
	)
	
	var correction_world_rad: Vector3 = transform.basis * Vector3(
		deg_to_rad(correction_deg.x),
		deg_to_rad(correction_deg.y),
		deg_to_rad(correction_deg.z)
	)
	angular_velocity += correction_world_rad
	
	var correction_input_norm: Vector3 = Vector3(
		clamp((target_av_rad.x * (180.0 / PI) - av_deg.x) / turn_acceleration.x, -1, 1),
		clamp((target_av_rad.y * (180.0 / PI) - av_deg.y) / turn_acceleration.y, -1, 1),
		clamp((target_av_rad.z * (180.0 / PI) - av_deg.z) / turn_acceleration.z, -1, 1)
	)
	
	var effective: Vector3 = (correction_input_norm + control_input) * g_scale
	
	effective_input.x = clamp(effective.x, -1, 1)
	effective_input.y = clamp(effective.y, -1, 1)
	effective_input.z = clamp(effective.z, -1, 1)
	
	if _debug_print_timer < delta * 2 and control_input.length_squared() > 0.01:
		print("[DEBUG] STEERING: power=", "%.2f" % steering_power, 
			  " | g_scale=", "%.2f" % g_scale,
			  " | ang_vel=", "%.2f" % angular_velocity.length())

# ============================================================================
# RADAR ALTIMETER
# ============================================================================
func update_radar_altimeter():
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		global_transform.origin, 
		global_transform.origin + Vector3.DOWN * radar_altimeter_max_distance, 
		radar_alt_mask
	)
	var result: Dictionary = space_state.intersect_ray(query)
	
	if result:
		radar_alt = result.position.distance_to(global_transform.origin)
	else:
		radar_alt = INF

# ============================================================================
# CRASH DETECTION
# ============================================================================
func _on_body_entered(body: Node) -> void:
	print("[DEBUG] _on_body_entered() | body=", body.name, " | type=", body.get_class())
	if body is StaticBody3D or body is RigidBody3D:
		if body.is_in_group("Ground"):
			if !crashed:
				health = 0
				crashed = true
				freeze = true
				freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
				print("[DEBUG] *** CRASH DETECTED ***")
				for go in graphics:
					go.visible = false
