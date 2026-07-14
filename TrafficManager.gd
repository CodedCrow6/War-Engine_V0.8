extends Node3D
class_name TrafficManager

## Spawns and manages a population of wandering traffic vehicles across the
## NavigationMesh baked from RoadNetwork's road collision shapes.
##
## SETUP:
## 1. Place this node somewhere sensible in the scene (e.g. as a sibling
##    of RoadNetwork).
## 2. Assign one or more vehicle scenes (each must have TrafficVehicleAI /
##    a VehicleBody3D + NavigationAgent3D setup) to vehicle_scenes.
## 3. Optionally assign target_node_path to your player so traffic spawns
##    and despawns relative to them instead of blindly filling the map.

@export_group("Spawning")
@export var vehicle_scenes: Array[PackedScene] = []
@export var max_vehicles: int = 12
@export var spawn_interval: float = 1.5
@export var spawn_height_offset: float = 0.3

@export_group("Population Control (optional player-relative culling)")
@export var target_node_path: NodePath          # leave empty to disable distance-based logic
@export var despawn_distance: float = 250.0
@export var spawn_min_distance_from_target: float = 30.0
@export var spawn_max_distance_from_target: float = 150.0
@export var spawn_point_search_attempts: int = 10

var _target_node: Node3D
var _active_vehicles: Array[Node3D] = []
var _spawn_timer: float = 0.0
var _nav_map: RID


func _ready() -> void:
	if target_node_path != NodePath():
		_target_node = get_node_or_null(target_node_path)

	_nav_map = get_world_3d().navigation_map
	call_deferred("_fill_initial_population")


func _process(delta: float) -> void:
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = spawn_interval
		_try_spawn_vehicle()

	if _target_node:
		_cull_distant_vehicles()


func _fill_initial_population() -> void:
	for i in range(max_vehicles):
		_try_spawn_vehicle()


func _try_spawn_vehicle() -> void:
	if _active_vehicles.size() >= max_vehicles:
		return
	if vehicle_scenes.is_empty():
		push_warning("TrafficManager has no vehicle_scenes assigned.")
		return
	if not _nav_map.is_valid():
		return

	var spawn_point: Vector3 = _find_spawn_point()
	if spawn_point == Vector3.INF:
		return

	var scene: PackedScene = vehicle_scenes.pick_random()
	var vehicle: Node3D = scene.instantiate()
	add_child(vehicle)
	vehicle.global_position = spawn_point + Vector3.UP * spawn_height_offset
	_active_vehicles.append(vehicle)
	vehicle.tree_exiting.connect(_on_vehicle_removed.bind(vehicle))


func _find_spawn_point() -> Vector3:
	for attempt in range(spawn_point_search_attempts):
		var point: Vector3 = NavigationServer3D.map_get_random_point(_nav_map, 1, true)
		if not _target_node:
			return point
		var dist: float = point.distance_to(_target_node.global_position)
		if dist >= spawn_min_distance_from_target and dist <= spawn_max_distance_from_target:
			return point
	return Vector3.INF


func _cull_distant_vehicles() -> void:
	for vehicle in _active_vehicles.duplicate():
		if not is_instance_valid(vehicle):
			continue
		if vehicle.global_position.distance_to(_target_node.global_position) > despawn_distance:
			_active_vehicles.erase(vehicle)
			vehicle.queue_free()


func _on_vehicle_removed(vehicle: Node3D) -> void:
	_active_vehicles.erase(vehicle)
