class_name Runway
extends Node3D


@export var length: float = 1000.0

var direction: Vector3 = Vector3.FORWARD
var end1: Vector3
var end2: Vector3

func _ready():
	direction = global_transform.basis.z
	var half_len: float = length / 2.0
	end1 = global_position + direction * half_len
	end2 = global_position - direction * half_len

func get_closest_touchdown(position: Vector3) -> Dictionary:
	var dist1: float = position.distance_squared_to(end1)
	var dist2: float = position.distance_squared_to(end2)
	
	if dist1 < dist2:
		return {"position": end1, "direction": -direction}
	else:
		return {"position": end2, "direction": direction}
