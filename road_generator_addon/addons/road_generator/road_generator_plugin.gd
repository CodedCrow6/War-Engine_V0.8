## res://addons/road_generator/road_generator_plugin.gd
## RoadGeneratorPlugin
##
## Editor entry point. Adds a custom node type (RoadPath3D) and a dock
## button that scans the current scene for RoadPath3D nodes, auto-detects
## junctions where road endpoints meet, and bakes the whole network into
## MeshInstance3D nodes (with optional collision).
@tool
extends EditorPlugin

const RoadPath3D = preload("res://addons/road_generator/nodes/road_path_3d.gd")
const RoadNetworkGenerator = preload("res://addons/road_generator/generation/road_network_generator.gd")

var _dock: Control


func _enter_tree() -> void:
	add_custom_type(
		"RoadPath3D",
		"Path3D",
		RoadPath3D,
		null # TODO: drop an icon at res://addons/road_generator/icon.svg and preload it here
	)

	_dock = _build_dock()
	add_control_to_dock(DOCK_SLOT_LEFT_UL, _dock)


func _exit_tree() -> void:
	remove_custom_type("RoadPath3D")
	if _dock:
		remove_control_from_docks(_dock)
		_dock.queue_free()


func _build_dock() -> Control:
	var panel := VBoxContainer.new()
	panel.name = "RoadGenerator"

	var label := Label.new()
	label.text = "Road Generator"
	panel.add_child(label)

	var generate_button := Button.new()
	generate_button.text = "Generate Road Network"
	generate_button.pressed.connect(_on_generate_pressed)
	panel.add_child(generate_button)

	var clear_button := Button.new()
	clear_button.text = "Clear Generated Meshes"
	clear_button.pressed.connect(_on_clear_pressed)
	panel.add_child(clear_button)

	return panel


func _on_generate_pressed() -> void:
	var root := get_editor_interface().get_edited_scene_root()
	if not root:
		push_warning("[RoadGenerator] No scene open.")
		return

	var generator := RoadNetworkGenerator.new()
	generator.generate(root)

	print("[RoadGenerator] Network generated.")


func _on_clear_pressed() -> void:
	var root := get_editor_interface().get_edited_scene_root()
	if not root:
		return

	var generator := RoadNetworkGenerator.new()
	generator.clear_generated(root)

	print("[RoadGenerator] Generated meshes cleared.")
