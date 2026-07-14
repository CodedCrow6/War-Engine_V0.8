extends Node3D

class_name AIController

@export var plane_controller: PlaneController
@export var steering_speed: float = 2.0
@export var min_speed: float = 50.0
@export var max_speed: float = 150.0
@export var recover_speed_min: float = 80.0
@export var recover_speed_max: float = 120.0
@export var ground_collision_mask: int = 1
@export var ground_collision_distance: float = 100.0
@export var ground_avoidance_angle: float = 10.0
@export var ground_avoidance_min_speed: float = 100.0
@export var ground_avoidance_max_speed: float = 200.0
@export var pitch_up_threshold: float = -10.0
@export var fine_steering_angle: float = 5.0
@export var roll_factor: float = 0.5
@export var yaw_factor: float = 0.5
@export var can_use_missiles: bool = true
@export var can_use_cannon: bool = true
@export var missile_lock_firing_delay: float = 2.0
@export var missile_firing_cooldown: float = 5.0
@export var missile_min_range: float = 500.0
@export var missile_max_range: float = 5000.0
@export var missile_max_fire_angle: float = 30.0
@export var bullet_speed: float = 1000.0
@export var cannon_range: float = 1000.0
@export var cannon_max_fire_angle: float = 10.0
@export var cannon_burst_length: float = 2.0
@export var cannon_burst_cooldown: float = 5.0
@export var min_missile_dodge_distance: float = 200.0
@export var reaction_delay_min: float = 0.1
@export var reaction_delay_max: float = 0.5
@export var reaction_delay_distance: float = 1000.0

var self_target: Target
var target_plane: PlaneController
var last_input: Vector3 = Vector3.ZERO
var is_recovering_speed: bool = false
var missile_delay_timer: float = 0.0
var missile_cooldown_timer: float = 0.0
var cannon_firing: bool = false
var cannon_burst_timer: float = 0.0
var cannon_cooldown_timer: float = 0.0

# Using an Array as a Queue for input history
var input_queue: Array = []
var dodging: bool = false
var last_dodge_point: Vector3 = Vector3.ZERO
var dodge_offsets: Array[Vector3] = []
const DODGE_UPDATE_INTERVAL: float = 0.25
var dodge_timer: float = 0.0

func _ready():
	if plane_controller:
		self_target = plane_controller.get_node_or_null("Target") as Target
		if plane_controller.target:
			target_plane = plane_controller.target.plane
			
	dodge_offsets = [
		Vector3(0, 1, 0),
		Vector3(0, -1, 0),
		Vector3(1, 0, 0),
		Vector3(-1, 0, 0)
	]

func avoid_ground() -> Vector3:
	var roll: float = plane_controller.global_transform.basis.get_euler().z
	if roll > PI: roll -= TAU
	return Vector3(-1, 0, clamp(-roll * roll_factor, -1, 1))

func recover_speed() -> Vector3:
	var roll: float = plane_controller.global_transform.basis.get_euler().z
	var pitch: float = plane_controller.global_transform.basis.get_euler().x
	if roll > PI: roll -= TAU
	if pitch > PI: pitch -= TAU
	return Vector3(clamp(-pitch, -1, 1), 0, clamp(-roll * roll_factor, -1, 1))

func get_target_position() -> Vector3:
	if !plane_controller.target: return plane_controller.global_position
	var target_pos: Vector3 = plane_controller.target.position
	if plane_controller.global_position.distance_to(target_pos) < cannon_range:
		return Utilities.first_order_intercept(plane_controller.global_position, plane_controller.linear_velocity, bullet_speed, target_pos, plane_controller.target.velocity)
	return target_pos

func calculate_steering(dt: float, target_position: Vector3) -> Vector3:
	if plane_controller.target and target_plane and target_plane.dead:
		return Vector3.ZERO
		
	var error: Vector3 = plane_controller.global_transform.basis.inverse() * (target_position - plane_controller.global_position)
	var error_dir: Vector3 = error.normalized()
	
	var pitch_error: Vector3 = Vector3(0, error.y, error.z).normalized()
	var roll_error: Vector3 = Vector3(error.x, error.y, 0).normalized()
	var yaw_error: Vector3 = Vector3(error.x, 0, error.z).normalized()
	
	var target_input: Vector3 = Vector3.ZERO
	
	# Signed angle calculation in Godot
	var pitch: float = rad_to_deg(Vector3.FORWARD.signed_angle_to(pitch_error, Vector3.RIGHT))
	if -pitch < pitch_up_threshold: pitch += 360.0
	target_input.x = pitch
	
	if Vector3.FORWARD.angle_to(error_dir) < deg_to_rad(fine_steering_angle):
		var yaw: float = rad_to_deg(Vector3.FORWARD.signed_angle_to(yaw_error, Vector3.UP))
		target_input.y = yaw * yaw_factor
	else:
		var roll: float = rad_to_deg(Vector3.UP.signed_angle_to(roll_error, Vector3.FORWARD))
		target_input.z = roll * roll_factor
		
	# Clamp each component individually
	target_input.x = clamp(target_input.x, -1, 1)
	target_input.y = clamp(target_input.y, -1, 1)
	target_input.z = clamp(target_input.z, -1, 1)
	
	last_input = last_input.lerp(target_input, steering_speed * dt)
	return last_input

func get_missile_dodge_position(dt: float, missile: Missile) -> Vector3:
	dodge_timer = max(0, dodge_timer - dt)
	var missile_pos: Vector3 = missile.global_position
	var dist: float = max(min_missile_dodge_distance, missile_pos.distance_to(plane_controller.global_position))
	
	if dodge_timer == 0:
		var missile_forward: Vector3 = missile.global_transform.basis.z
		dodge_offsets.clear()
		dodge_offsets.append(Vector3(0, dist, 0))
		dodge_offsets.append(Vector3(0, -dist, 0))
		dodge_offsets.append(missile_forward.cross(Vector3.UP) * dist)
		dodge_offsets.append(missile_forward.cross(Vector3.UP) * -dist)
		dodge_timer = DODGE_UPDATE_INTERVAL
		
	var min_dist: float = INF
	var min_dodge: Vector3 = missile_pos + dodge_offsets[0]
	
	for offset in dodge_offsets:
		var dodge_pos: Vector3 = missile_pos + offset
		var offset_dist: float = dodge_pos.distance_to(last_dodge_point)
		if offset_dist < min_dist:
			min_dodge = dodge_pos
			min_dist = offset_dist
			
	last_dodge_point = min_dodge
	return min_dodge

func calculate_throttle(min_s: float, max_s: float) -> float:
	if plane_controller.local_velocity.z < min_s: return 1.0
	if plane_controller.local_velocity.z > max_s: return -1.0
	return 0.0

func calculate_weapons(dt: float):
	if !plane_controller.target: return
	if can_use_missiles: calculate_missiles(dt)
	if can_use_cannon: calculate_cannon(dt)

func calculate_missiles(dt: float):
	missile_delay_timer = max(0, missile_delay_timer - dt)
	missile_cooldown_timer = max(0, missile_cooldown_timer - dt)
	
	var error: Vector3 = plane_controller.target.position - plane_controller.global_position
	var _range: float = error.length()
	var target_dir: Vector3 = error.normalized()
	var target_angle: float = rad_to_deg(plane_controller.global_transform.basis.z.angle_to(target_dir))
	
	if !plane_controller.missile_locked or (target_angle > missile_max_fire_angle and (180 - target_angle) > missile_max_fire_angle):
		missile_delay_timer = missile_lock_firing_delay
		
	if _range < missile_max_range and _range > missile_min_range and missile_delay_timer == 0 and missile_cooldown_timer == 0:
		plane_controller.try_fire_missile()
		missile_cooldown_timer = missile_firing_cooldown

func calculate_cannon(dt: float):
	if target_plane and target_plane.dead:
		cannon_firing = false
		return
		
	if cannon_firing:
		cannon_burst_timer = max(0, cannon_burst_timer - dt)
		if cannon_burst_timer == 0:
			cannon_firing = false
			cannon_cooldown_timer = cannon_burst_cooldown
			plane_controller.set_cannon_input(false)
	else:
		cannon_cooldown_timer = max(0, cannon_cooldown_timer - dt)
		var target_pos: Vector3 = Utilities.first_order_intercept(plane_controller.global_position, plane_controller.linear_velocity, bullet_speed, plane_controller.target.position, plane_controller.target.velocity)
		var error: Vector3 = target_pos - plane_controller.global_position
		var _range: float = error.length()
		var target_dir: Vector3 = error.normalized()
		var target_angle: float = rad_to_deg(plane_controller.global_transform.basis.z.angle_to(target_dir))
		
		if _range < cannon_range and target_angle < cannon_max_fire_angle and cannon_cooldown_timer == 0:
			cannon_firing = true
			cannon_burst_timer = cannon_burst_length
			plane_controller.set_cannon_input(true)

func steer_to_target(dt: float, plane_pos: Vector3):
	var found_target: bool = false
	var steering: Vector3 = Vector3.ZERO
	var target_position: Vector3 = Vector3.ZERO
	var delay: float = reaction_delay_max
	
	if plane_pos.distance_to(plane_controller.global_position) < reaction_delay_distance:
		delay = reaction_delay_min
		
	while input_queue.size() > 0:
		var entry: Dictionary = input_queue.front()
		if entry.time + delay <= Time.get_ticks_msec() / 1000.0:
			target_position = entry.target_position
			input_queue.pop_front()
			found_target = true
		else:
			break
			
	if found_target:
		steering = calculate_steering(dt, target_position)
		
	plane_controller.set_control_input(steering)

func _physics_process(delta: float):
	if plane_controller.dead: return
	
	var steering: Vector3 = Vector3.ZERO
	var throttle: float = 0.0
	var emergency: bool = false
	var target_position: Vector3 = plane_controller.target.position if plane_controller.target else plane_controller.global_position
	
	# Ground Avoidance Raycast
	var velocity_rot: Basis = Basis.looking_at(plane_controller.linear_velocity.normalized(), Vector3.UP)
	var ray_dir: Vector3 = velocity_rot * Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(ground_avoidance_angle))
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(plane_controller.global_position, plane_controller.global_position + ray_dir * (ground_collision_distance + plane_controller.local_velocity.z), ground_collision_mask)
	var result: Dictionary = space_state.intersect_ray(query)
	
	if result:
		steering = avoid_ground()
		throttle = calculate_throttle(ground_avoidance_min_speed, ground_avoidance_max_speed)
		emergency = true
	else:
		var incoming_missile: Missile = self_target.get_incoming_missile() if self_target else null
		if incoming_missile:
			if !dodging:
				dodging = true
				last_dodge_point = plane_controller.global_position
				dodge_timer = 0
			var dodge_pos: Vector3 = get_missile_dodge_position(delta, incoming_missile)
			steering = calculate_steering(delta, dodge_pos)
			emergency = true
		else:
			dodging = false
			target_position = get_target_position()
			
		if !incoming_missile and (plane_controller.local_velocity.z < recover_speed_min or is_recovering_speed):
			is_recovering_speed = plane_controller.local_velocity.z < recover_speed_max
			steering = recover_speed()
			throttle = 1.0
			emergency = true
		else:
			throttle = calculate_throttle(min_speed, max_speed)
			
	input_queue.append({"time": Time.get_ticks_msec() / 1000.0, "target_position": target_position})
	plane_controller.set_throttle_input(throttle)
	
	if emergency:
		if is_recovering_speed:
			steering.x = clamp(steering.x, -0.5, 0.5)
		plane_controller.set_control_input(steering)
	else:
		steer_to_target(delta, plane_controller.target.position if plane_controller.target else plane_controller.global_position)
		
	calculate_weapons(delta)
