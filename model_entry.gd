class_name ModelEntry
extends Resource

@export var scene: PackedScene
@export var id := 0
@export var scene_name : StringName

var cached_size : Vector3
var initialized := false

func get_size() -> Vector3:

	if initialized:
		return cached_size

	if scene == null:
		return Vector3.ZERO

	var instance = scene.instantiate()
	var mesh = _find_mesh(instance)

	if mesh:
		cached_size = mesh.mesh.get_aabb().size

	instance.queue_free()

	initialized = true

	return cached_size


func _find_mesh(node: Node) -> MeshInstance3D:

	if node is MeshInstance3D:
		return node

	for child in node.get_children():

		var result = _find_mesh(child)

		if result:
			return result

	return null
