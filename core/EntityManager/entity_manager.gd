class_name EntityManager
extends Node
# Autoload name: EntityManager

## Container node all dynamic entities are spawned under, so SaveManager
## can clear them wholesale on load without touching static level geometry.
@export var dynamic_entity_root_path: NodePath
var _dynamic_root: Node

var _registry: Dictionary = {} # persistent_uid -> Node

func _ready() -> void:
	_dynamic_root = get_node(dynamic_entity_root_path)

func register(entity: Node, saveable: SaveableEntity) -> void:
	_registry[saveable.persistent_uid] = entity

func unregister(uid: String) -> void:
	_registry.erase(uid)

func get_entity(uid: String) -> Node:
	return _registry.get(uid, null)

func despawn_all_dynamic() -> void:
	for child in _dynamic_root.get_children():
		var saveable: SaveableEntity = _find_saveable(child)
		if saveable:
			_registry.erase(saveable.persistent_uid)
		child.queue_free()
	_registry.clear()

func spawn_from_record(uid: String, record: Dictionary) -> Node:
	var scene: PackedScene = load(record["scene_path"])
	if not scene:
		push_error("SaveManager: could not load scene %s" % record["scene_path"])
		return null
	var instance := scene.instantiate()
	_dynamic_root.add_child(instance)

	var saveable := _find_saveable(instance)
	if saveable:
		saveable.persistent_uid = uid
		saveable.apply_save_data(record.get("data", {}))
		register(instance, saveable)
	return instance

func get_all_saveable_dynamic() -> Array:
	var result: Array = []
	for child in _dynamic_root.get_children():
		var saveable := _find_saveable(child)
		if saveable and saveable.is_dynamic:
			result.append(saveable)
	return result

func _find_saveable(node: Node) -> SaveableEntity:
	for child in node.get_children():
		if child is SaveableEntity:
			return child
	return null
