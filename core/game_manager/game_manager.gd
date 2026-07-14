class_name GameManager
extends Node

const user_save_data: StringName = "res:/user_data/save_data.json"

@onready var ui_root: Control = $UICanvasLayer/UIRoot
@onready var overlay_root: Control = $UIOverlayCanvasLayer/OverlayRoot
@onready var transition_root: Control = $SceneTransitionCanvasLayer/TransitionRoot
@onready var game_play_root: Node3D = $GamePlayRoot

@export_category("Configuration")
@export var scene_dict: Dictionary = {
	"main_menu" : null,
	"settings_menu" : null,
	"game_scene" : null
}
	
@export var init_scene: PackedScene
@export var persistance_manager: PersistanceManager

var current_scene

func _ready() -> void:
	if init_scene:
		_change_scene(init_scene)

func _change_scene(scene: PackedScene) -> void:
	var new_scene = scene.instantiate()
	if current_scene:
		current_scene.queue_free()
		
	if new_scene.is_ui == true:
		ui_root.add_child(new_scene)
	elif new_scene.is_ui == false:
		var check = data_manager.check_save_game()
		if check == true:
			var persistant_data = data_manager.load_game()
			game_play_root.load_game_data(persistant_data)
			if new_scene.is_ready == true:
				game_play_root.add_child(new_scene)

func _transition(new_scene_name: StringName) -> void:
	if scene_dict.has(new_scene_name):
		_change_scene(scene_dict[new_scene_name])
