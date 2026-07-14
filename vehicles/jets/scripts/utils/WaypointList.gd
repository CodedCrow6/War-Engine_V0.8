class_name WaypointList
extends Node3D


@export var waypoints: Array[Waypoint] = []
var current_index: int = 0

func start_waypoints(start_pos: Vector3) -> Dictionary:
	current_index = 0
	# Find nearest waypoint
	var min_dist: float = INF
	for i in range(waypoints.size()):
		var dist: float = start_pos.distance_to(waypoints[i].global_position)
		if dist < min_dist:
			min_dist = dist
			current_index = i
	return {"current_index": current_index, "finished": false}

func update(current_pos: Vector3) -> Dictionary:
	if current_index >= waypoints.size():
		return {"current_position": Vector3.ZERO, "finished": true}
		
	var wp: Waypoint = waypoints[current_index]
	if current_pos.distance_to(wp.global_position) < 50.0: # Arrival threshold
		current_index += 1
		
	if current_index >= waypoints.size():
		return {"current_position": wp.global_position, "finished": true}
		
	return {"current_position": waypoints[current_index].global_position, "finished": false}
