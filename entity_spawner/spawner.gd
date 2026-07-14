class_name EntitySpawner
extends Node3D

@onready var entities: Dictionary = {}
var entity_index: int = 0

var animation_offset_time_range: Vector2 = Vector2(0.2, 0.8)

signal entities_spawned

func add_entity(scene: PackedScene, pos: Vector3, health: float) -> void:
	entities[entity_index] = [scene, pos, health]
	entity_index += 1

func spawn_entities() -> void:
	for entity in entities:
		var e = entity[0].instantiate()
		if e:
			e.global_position = entity[1]
			e.health = entity[2]
	entities_spawned.emit()
