extends VehicleBody3D
class_name TrafficVehicleAI

## Drives this vehicle to random points along the baked NavigationMesh,
## waits a bit, then picks a new destination and repeats.
##
## SETUP:
## 1. Attach this script to a VehicleBody3D that has 4x VehicleWheel3D children
##    (mark the front two "Use As Steering").
## 2. Add a NavigationAgent3D child node and assign it below (or leave it -
##    it will auto-find a child called "NavigationAgent3D").
## 3. Make sure the vehicle spawns inside/above a baked NavigationRegion3D
##    so NavigationServer3D can find a map for it.

signal destination_reached
signal destination_changed(new_destination: Vector3)

@export_group("Navigation")
@export var nav_agent: NavigationAgent3D
@export var arrival_distance: float = 4.0
@export var path_desired_distance: float = 2.0
@export var min_wait_time: float = 2.0
@export var max_wait_time: float = 8.0

@export_group("Driving")
@export var max_engine_force: float = 250.0
@export var max_steer_angle: float = 0.6            # radians
@export var steer_speed: float = 4.0                 # how fast the wheel turns toward target steer
@export var brake_force: float = 40.0
@export var max_speed_kmh: float = 45.0
@export var slow_down_turn_ratio: float = 0.6         # 0-1, fraction of max_steer_angle that counts as "sharp"

@export_group("Wheels (auto-detected if left empty)")
@export var steering_wheels: Array[VehicleWheel3D] = []

enum State { DRIVING, WAITING, IDLE }
var _state: State = State.IDLE
var _wait_timer: float = 0.0
var _current_steer: float = 0.0


func _ready() -> void:
	if not nav_agent:
		nav_agent = get_node_or_null("NavigationAgent3D")
	if not nav_agent:
		push_error("TrafficVehicleAI on '%s' has no NavigationAgent3D assigned or found as a child." % name)
		set_physics_process(false)
		return

	if steering_wheels.is_empty():
		for child in get_children():
			if child is VehicleWheel3D and child.use_as_steering:
				steering_wheels.append(child)

	nav_agent.path_desired_distance = path_desired_distance
	nav_agent.target_desired_distance = arrival_distance

	# Give the nav map a frame to sync before requesting a random point.
	call_deferred("_pick_new_destination")


func _physics_process(delta: float) -> void:
	match _state:
		State.DRIVING:
			_drive(delta)
		State.WAITING:
			_wait_timer -= delta
			_apply_brakes(delta)
			if _wait_timer <= 0.0:
				_pick_new_destination()
		State.IDLE:
			_apply_brakes(delta)


func _drive(delta: float) -> void:
	if nav_agent.is_navigation_finished():
		_arrive()
		return

	var next_point: Vector3 = nav_agent.get_next_path_position()
	var to_target: Vector3 = next_point - global_position
	to_target.y = 0.0

	if to_target.length() < 0.01:
		return

	var local_target: Vector3 = global_transform.basis.inverse() * to_target.normalized()
	var target_steer: float = clamp(-local_target.x, -1.0, 1.0) * max_steer_angle

	_current_steer = move_toward(_current_steer, target_steer, steer_speed * delta)
	steering = _current_steer
	for wheel in steering_wheels:
		wheel.steering = _current_steer

	# VehicleBody3D moves along -Z in local space.
	var forward_speed_kmh: float = -linear_velocity.dot(global_transform.basis.z) * 3.6
	var turn_sharpness: float = abs(target_steer) / max_steer_angle

	var speed_cap: float = max_speed_kmh
	if turn_sharpness > slow_down_turn_ratio:
		speed_cap = max_speed_kmh * 0.4

	if forward_speed_kmh < speed_cap:
		engine_force = max_engine_force
		brake = 0.0
	else:
		engine_force = 0.0
		brake = brake_force * 0.25


func _arrive() -> void:
	_state = State.WAITING
	_wait_timer = randf_range(min_wait_time, max_wait_time)
	engine_force = 0.0
	destination_reached.emit()


func _apply_brakes(delta: float) -> void:
	engine_force = 0.0
	brake = brake_force
	_current_steer = move_toward(_current_steer, 0.0, steer_speed * delta)
	steering = _current_steer
	for wheel in steering_wheels:
		wheel.steering = _current_steer


func _pick_new_destination() -> void:
	if not nav_agent:
		return

	var map_rid: RID = nav_agent.get_navigation_map()
	if not map_rid.is_valid():
		_state = State.IDLE
		return

	var point: Vector3 = NavigationServer3D.map_get_random_point(map_rid, 1, true)
	nav_agent.target_position = point
	_state = State.DRIVING
	destination_changed.emit(point)
