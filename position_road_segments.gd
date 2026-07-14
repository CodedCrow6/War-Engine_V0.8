@tool
extends EditorScript

var segments: Array[MeshInstance3D]
var distance_interval: float = 5.0

func _run() -> void:
	var root_road = get_root_road_segment()

	for segment in root_road.get_children():
		if segment is MeshInstance3D:
			segments.append(segment)

	if segments.size() > 0:
		position_segments()
		save_scene()

func position_segments() -> void:
	var index: int = 0
	var base_pos: Vector3
	for segment in segments:
		if index == 0:
			base_pos = segment.global_position
			index += 1
		else:
			segment.global_position.x = base_pos.x + (distance_interval * index)
			index += 1
		
func get_root_road_segment() -> Node3D:
	var scene = EditorInterface.get_edited_scene_root()
	var root_road_segment = scene.find_child("RootRoadSegment", true)
	if root_road_segment:
		return root_road_segment
	else:
		push_error("Could not find root road segment")
		return Node3D.new()

func save_scene() -> void:
	var scene_root := EditorInterface.get_edited_scene_root()

	if scene_root == null:
		push_error("No active scene to save.")
		return

	EditorInterface.mark_scene_as_unsaved()

	var saved := EditorInterface.save_scene()

	if saved == OK:
		print("Scene saved successfully.")
	else:
		push_error("Failed to save scene. Error code: %s" % saved)
	
