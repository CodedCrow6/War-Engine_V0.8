extends Control

@export_category("Configuration")
@export var audio_manager: UIAudioManager
@export var is_ui: bool = true

# ============================================================================ #
# Pressed
# ============================================================================ #
func _on_deploy_btn_pressed() -> void:
	_play_audio("pressed")

func _on_armory_btn_pressed() -> void:
	_play_audio("pressed")

func _on_settings_btn_pressed() -> void:
	_play_audio("pressed")

func _on_quit_btn_pressed() -> void:
	_play_audio("pressed")
	
# ============================================================================ #
# Mouse entered
# ============================================================================ #
func _on_deploy_btn_mouse_entered() -> void:
	_play_audio("mouse_entered")
	
func _on_armory_btn_mouse_entered() -> void:
	_play_audio("mouse_entered")

func _on_quit_btn_mouse_entered() -> void:
	_play_audio("mouse_entered")

func _on_settings_btn_mouse_entered() -> void:
	_play_audio("mouse_entered")

# ============================================================================ #
# Utils
# ============================================================================ #
func _play_audio(stream_name: StringName) -> void:
	if audio_manager:
		audio_manager.play_audio(stream_name)
