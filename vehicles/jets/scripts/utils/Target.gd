class_name Target
extends Node3D


@export var target_name: String = "Target"
var plane_controller: PlaneController
var incoming_missiles: Array = [] # Changed from Array[Missile] to generic Array
var sort_timer: float = 0.0
const SORT_INTERVAL: float = 0.5

func _ready():
	plane_controller = get_parent() as PlaneController

func _physics_process(delta: float):
	sort_timer -= delta
	if sort_timer <= 0:
		sort_incoming_missiles()
		sort_timer = SORT_INTERVAL

func sort_incoming_missiles():
	# Sort based on distance, assuming the nodes in the array have a global_position
	incoming_missiles.sort_custom(func(a, b):
		return a.global_position.distance_to(global_position) < b.global_position.distance_to(global_position)
	)

func get_incoming_missile() -> Node: # Return Node instead of Missile
	if incoming_missiles.size() > 0:
		return incoming_missiles[0]
	return null

func notify_missile_launched(missile_node: Node, active: bool):
	if active:
		if not incoming_missiles.has(missile_node):
			incoming_missiles.append(missile_node)
	else:
		incoming_missiles.erase(missile_node)
	sort_incoming_missiles()
