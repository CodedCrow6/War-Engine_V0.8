class_name CivilianManager
extends Node3D

@export var civilian_scenes: Array[PackedScene]

@export var civilians_to_spawn: int = 20

@export var spawn_radius: float = 50.0

@export var random_rotation: bool = true

@export var minimum_spawn_distance: float = 5.0

func _ready() -> void:
	randomize()
	spawn_civilians()


func spawn_civilians() -> void:

	if civilian_scenes.is_empty():
		push_warning("No civilian scenes assigned.")
		return

	for i in range(civilians_to_spawn):

		var scene: PackedScene = civilian_scenes.pick_random()

		var civilian = scene.instantiate()

		var spawn_position = get_random_spawn_position()

		civilian.global_position = spawn_position

		if random_rotation:
			civilian.rotation.y = randf_range(0.0, TAU)

		add_child(civilian)


func get_random_spawn_position() -> Vector3:

	var angle = randf_range(0.0, TAU)

	var distance = randf_range(
		minimum_spawn_distance,
		spawn_radius
	)

	var offset = Vector3(
		cos(angle) * distance,
		0.0,
		sin(angle) * distance
	)

	return global_position + offset
