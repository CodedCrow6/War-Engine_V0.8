class_name PlaneAnimation
extends Node3D


@export var afterburner_graphics: Array[Node3D] = []
@export var afterburner_threshold: float = 0.9
@export var afterburner_min_size: float = 0.5
@export var afterburner_max_size: float = 1.5
@export var max_aileron_deflection: float = 20.0 # Degrees
@export var max_elevator_deflection: float = 20.0 # Degrees
@export var max_rudder_deflection: float = 20.0 # Degrees
@export var airbrake_deflection: float = 45.0 # Degrees
@export var flaps_deflection: float = 30.0 # Degrees
@export var deflection_speed: float = 5.0

@export var right_aileron: Node3D
@export var left_aileron: Node3D
@export var elevators: Array[Node3D] = []
@export var rudders: Array[Node3D] = []
@export var airbrake: Node3D
@export var flaps: Array[Node3D] = []
@export var missile_graphics: Array[Node3D] = []

var plane_controller: PlaneController
var neutral_poses: Dictionary = {}
var deflection: Vector3 = Vector3.ZERO
var airbrake_position: float = 0.0
var flaps_position: float = 0.0


func _ready():
	plane_controller = get_parent() as PlaneController
	for t in [right_aileron, left_aileron]:
		if t: add_neutral_pose(t)
	for t in elevators:
		add_neutral_pose(t)
	for t in rudders:
		add_neutral_pose(t)
	if airbrake: add_neutral_pose(airbrake)
	for t in flaps:
		add_neutral_pose(t)

func show_missile_graphic(index: int, _visible: bool):
	if index < missile_graphics.size():
		missile_graphics[index].visible = _visible

func add_neutral_pose(_transform: Node3D):
	neutral_poses[_transform] = transform.basis

func calculate_pose(_transform: Node3D, offset: Basis) -> Basis:
	return neutral_poses[_transform] * offset

func _process(delta: float):
	if !plane_controller: return
	
	# Update Afterburners
	var throttle: float = plane_controller.throttle
	var ab_t: float = clamp(inverse_lerp(afterburner_threshold, 1.0, throttle), 0.0, 1.0)
	var size: float = lerp(afterburner_min_size, afterburner_max_size, ab_t)
	
	for i in range(afterburner_graphics.size()):
		var go: Node3D = afterburner_graphics[i]
		go.visible = (throttle >= afterburner_threshold)
		if go.visible:
			go.scale = Vector3(size, size, size)
			
	# Update Control Surfaces
	var input: Vector3 = plane_controller.effective_input
	deflection.x = Utilities.move_to(deflection.x, input.x, deflection_speed, delta, -1, 1)
	deflection.y = Utilities.move_to(deflection.y, input.y, deflection_speed, delta, -1, 1)
	deflection.z = Utilities.move_to(deflection.z, input.z, deflection_speed, delta, -1, 1)
	
	if right_aileron:
		right_aileron.basis = calculate_pose(right_aileron, Basis.from_euler(Vector3(deg_to_rad(deflection.z * max_aileron_deflection), 0, 0)))
	if left_aileron:
		left_aileron.basis = calculate_pose(left_aileron, Basis.from_euler(Vector3(deg_to_rad(-deflection.z * max_aileron_deflection), 0, 0)))
		
	for t in elevators:
		t.basis = calculate_pose(t, Basis.from_euler(Vector3(deg_to_rad(deflection.x * max_elevator_deflection), 0, 0)))
		
	for t in rudders:
		t.basis = calculate_pose(t, Basis.from_euler(Vector3(0, deg_to_rad(-deflection.y * max_rudder_deflection), 0)))
		
	# Update Airbrakes
	var target_ab: float = 1.0 if plane_controller.airbrake_deployed else 0.0
	airbrake_position = Utilities.move_to(airbrake_position, target_ab, deflection_speed, delta)
	if airbrake:
		airbrake.basis = calculate_pose(airbrake, Basis.from_euler(Vector3(deg_to_rad(-airbrake_position * airbrake_deflection), 0, 0)))
		
	# Update Flaps
	var target_flaps: float = 1.0 if plane_controller.flaps_deployed else 0.0
	flaps_position = Utilities.move_to(flaps_position, target_flaps, deflection_speed, delta)
	for t in flaps:
		t.basis = calculate_pose(t, Basis.from_euler(Vector3(deg_to_rad(flaps_position * flaps_deflection), 0, 0)))
