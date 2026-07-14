class_name MainMenuScene
extends BaseUIScene

signal transition(new_scene_name: StringName)

@onready var campaign_btn: Button = $MarginContainer/VBoxContainer/MarginContainer/VBoxContainer/CampaignBtn
@onready var sandbox_btn: Button = $MarginContainer/VBoxContainer/MarginContainer/VBoxContainer/SandboxBtn
@onready var settings_btn: Button = $MarginContainer/VBoxContainer/MarginContainer/VBoxContainer/SettingsBtn
@onready var quit_btn: Button = $MarginContainer/VBoxContainer/MarginContainer/VBoxContainer/QuitBtn

@export var type: GlobalEnums.Scene_Type


func _on_campaign_btn_pressed() -> void:
	transition.emit("SandboxScene")

func _on_sandbox_btn_pressed() -> void:
	transition.emit("SandboxScene")

func _on_settings_btn_pressed() -> void:
	transition.emit("SettingsMenuScene")

func _on_quit_btn_pressed() -> void:
	queue_free()
