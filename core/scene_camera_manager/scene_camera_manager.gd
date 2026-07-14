class_name GlobalCameraManager
extends Node

var current_scene
var cameras: Dictionary = {
	"character_cameras" : "",
	"vehicle_cameras" : ""
}
var player: CharacterBody3D

func _ready() -> void:
	
	current_scene = get_tree().current_scene
	_get_cameras()

func _inspect_node_children(node: Node) -> Camera3D:
	var children = node.get_children()
	for child in children:
		if child is Camera3D:
			return child
		else:
			_inspect_node_children(child)
	return null

func _get_cameras() -> Array[Camera3D]:
	var characters: Array[CharacterBody3D]
	var vehicles: Array[RigidBody3D]
	var cams: Array[Camera3D]

	# Get characters in the scene
	for node in current_scene.get_children():
		if node is CharacterBody3D:
			characters.append(node)
		elif node is RigidBody3D and node.has_method("confirm_vehicle_type"):
			vehicles.append(node)

	# Check for character cameras and append to master list
	if characters.size() > 0:
		for character in characters:
			var camera = _inspect_node_children(character)
			if camera:
				cams.append(camera)
			else:
				continue

	# Check for vehicle cameras and append to master list
	if vehicles.size() > 0:
		for vehicle in vehicles:
			var camera = _inspect_node_children(vehicle)
			if camera:
				cams.append(camera)
			else:
				continue
	return cams 
