@tool
class_name SceneSeperator
extends Node

## Saves each direct child of the currently open scene's root as its own .tscn file.
## Attach to any node in the scene, then toggle "Run Export" on in the Inspector.

@export_dir var output_directory: String = "res://scenes/exported"
@export var run_export: bool = false:
	set(value):
		if value and Engine.is_editor_hint():
			_export_children()
		run_export = false


func _export_children() -> void:
	var scene_root: Node = get_tree().edited_scene_root
	if scene_root == null:
		push_warning("No scene is currently open in the editor.")
		return

	if not DirAccess.dir_exists_absolute(output_directory):
		var make_dir_error: int = DirAccess.make_dir_recursive_absolute(output_directory)
		if make_dir_error != OK:
			push_error("Could not create output directory: %s" % output_directory)
			return

	var saved_count: int = 0
	var failed_count: int = 0

	for child: Node in scene_root.get_children():
		if child == self:
			continue
		var result: Dictionary = _save_node_as_scene(child)
		if result["ok"]:
			saved_count += 1
		else:
			failed_count += 1
			push_warning("Failed to save '%s': %s" % [child.name, result["error"]])

	print("Saved %d scene(s) to %s (%d failed)." % [saved_count, output_directory, failed_count])


func _save_node_as_scene(node: Node) -> Dictionary:
	var original_owner: Node = node.owner
	var original_child_owners: Dictionary = {}
	_collect_owners(node, original_child_owners)

	node.owner = null
	_set_owner_recursive(node, node)

	var packed_scene: PackedScene = PackedScene.new()
	var pack_error: int = packed_scene.pack(node)
	var result: Dictionary = {"ok": false, "error": ""}

	if pack_error == OK:
		var file_name: String = _sanitize_file_name(node.name)
		var save_path: String = output_directory.path_join(file_name + ".tscn")
		var save_error: int = ResourceSaver.save(packed_scene, save_path)
		if save_error == OK:
			result["ok"] = true
		else:
			result["error"] = "ResourceSaver.save failed with error %d" % save_error
	else:
		result["error"] = "PackedScene.pack failed with error %d" % pack_error

	node.owner = original_owner
	_restore_owners(node, original_child_owners)

	return result


func _collect_owners(node: Node, storage: Dictionary) -> void:
	for descendant: Node in node.get_children():
		storage[descendant] = descendant.owner
		_collect_owners(descendant, storage)


func _set_owner_recursive(node: Node, new_owner: Node) -> void:
	for descendant: Node in node.get_children():
		descendant.owner = new_owner
		_set_owner_recursive(descendant, new_owner)


func _restore_owners(node: Node, storage: Dictionary) -> void:
	for descendant: Node in node.get_children():
		if storage.has(descendant):
			descendant.owner = storage[descendant]
		_restore_owners(descendant, storage)


func _sanitize_file_name(source: String) -> String:
	var result: String = source.strip_edges()
	if result.is_empty():
		return "UnnamedScene"
	var invalid_characters: PackedStringArray = PackedStringArray([".", ":", "@", "/", "\\", "\"", "%", "*", "?"])
	for invalid_character: String in invalid_characters:
		result = result.replace(invalid_character, "_")
	return result
