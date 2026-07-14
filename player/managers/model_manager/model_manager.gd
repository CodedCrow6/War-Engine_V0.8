class_name ModelManager
extends Node3D

@export var skeleton: Skeleton3D
@export var animation_tree: AnimationTree
@export var parent: CharacterBody3D

var is_moving: bool = false
var playback
var parent_state: Dictionary = {}


func _ready() -> void:
	if parent == null:
		return
		
	if animation_tree == null:
		return
		
	playback = animation_tree.get("parameters/playback")
	animation_tree.advance_expression_base_node = get_path()

func _process(_delta: float) -> void:
	if parent && animation_tree:
		parent_state = _update_parent_state()
		if parent_state:
			_update_animation()

func _update_animation() -> void:
	if parent_state.has("velocity"):
		var velocity_length = parent_state["velocity"].length()
		if velocity_length >= 0.01 && parent_state["is_on_floor"] == true:
			playback.travel("RifleMove")
		elif velocity_length < 0.01 && parent_state["is_on_floor"] == true:
			playback.travel("RifleIdle")

func _update_parent_state() -> Dictionary:
	var state = parent.get_state()
	if state:
		return state
	return {}
