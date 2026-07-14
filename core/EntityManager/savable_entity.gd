class_name SaveableEntity
extends Node

## Persistent identity that survives despawn/respawn across saves.
## Left empty in the editor — generated once on first _ready() and
## expected to be re-applied by EntityManager when respawning from save data.
@export var persistent_uid: String = ""

## Path to the PackedScene used to respawn this entity. Required for
## anything dynamically spawned (NPCs, vehicles). Leave empty for the
## player, since the player scene is always already present.
@export var scene_path: String = ""

## Set true for entities that should be despawned/respawned on load
## (NPCs, vehicles). False for the player, which is repositioned in place.
@export var is_dynamic: bool = true

func _ready() -> void:
	if persistent_uid.is_empty():
		persistent_uid = _generate_uid()
	add_to_group("saveable")

func _generate_uid() -> String:
	return "%d_%d" % [Time.get_unix_time_from_system(), randi()]

## Owner node must implement these two — duck-typed rather than a formal
## interface since GDScript has no interfaces. SaveManager checks
## has_method() before calling.
func get_save_data() -> Dictionary:
	var owner_node := get_parent()
	if owner_node.has_method("get_save_data"):
		return owner_node.get_save_data()
	return {}

func apply_save_data(data: Dictionary) -> void:
	var owner_node := get_parent()
	if owner_node.has_method("apply_save_data"):
		owner_node.apply_save_data(data)
