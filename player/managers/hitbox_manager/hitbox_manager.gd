class_name HitboxManager
extends Node3D

var hitboxes: Array[Node]

func _ready() -> void:
	for child in get_children():
		if child is HitboxArea:
			hitboxes.append(child)
