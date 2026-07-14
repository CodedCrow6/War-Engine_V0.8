class_name PauseOverlayScene
extends Control

signal transition(new_scene_name: StringName)

@onready var continue_btn: Button = $MarginContainer/VBoxContainer/ContinueBtn
@onready var settings_btn: Button = $MarginContainer/VBoxContainer/SettingsBtn
@onready var save_game_btn: Button = $MarginContainer/VBoxContainer/SaveGameBtn
@onready var suicide_btn: Button = $MarginContainer/VBoxContainer/SuicideBtn
@onready var quit_btn: Button = $MarginContainer/VBoxContainer/QuitBtn

@export var type: GlobalEnums.Scene_Type


func _on_continue_btn_pressed() -> void:
	_hide_scene()

func _on_settings_btn_pressed() -> void:
	transition.emit("SettingsMenuScene")

func _on_save_game_btn_pressed() -> void:
	pass

func _on_suicide_btn_pressed() -> void:
	pass

func _on_quit_btn_pressed() -> void:
	transition.emit("MainMenuScene")

func _hide_scene() -> void:
	visible = false
