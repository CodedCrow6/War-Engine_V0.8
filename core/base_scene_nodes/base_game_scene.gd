class_name BaseGameScene
extends Node3D

@export var scene_camera_manager: GlobalCameraManager

var player: PlayerController
var enemys: Array[CharacterBody3D]


func _ready() -> void:
	if scene_camera_manager == null:
		return
	
func _debug_print(message: String) -> void:
	GlobalLogger.log_error(self, "[SceneCameraManager] " + str(message) + "[" + str(self.name) + "]")

func load_game_data(_persistant_data) -> void:
	pass

func save_game_data() -> void:
	pass

func start_new_game() -> void:
	pass
