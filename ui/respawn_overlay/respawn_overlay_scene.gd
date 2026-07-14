class_name RespawnOverlay
extends Control

@onready var texture_rect: TextureRect = $TextureRect
@onready var your_dead_label: Label = $RespawnText/VBoxContainer/YourDeadLabel

@onready var respawn_text_label: Label = $RespawnText/VBoxContainer/RespawnText
@onready var respawn_time_label: Label = $RespawnText/VBoxContainer/RespawnTime

@onready var buttons_h_box_container: HBoxContainer = $RespawnText/VBoxContainer/ButtonsHBoxContainer
@onready var respawn_text: CenterContainer = $RespawnText

@onready var death_overlay_texture: TextureRect = $DeathOverlayTexture
@onready var color_rect: ColorRect = $ColorRect

@export var respawn_time: int = 12

@export var transition_time: float = 3.0

var respawn_timer: float = 0.0

func _process(delta: float) -> void:
	color_rect.self_modulate = lerp(color_rect.self_modulate, Color(0.38, 0.38, 0.38, 1.0), delta * transition_time)
	
	death_overlay_texture.visible = true
	respawn_time_label.text = str(respawn_time)
	respawn_text.visible = true
	respawn_text.self_modulate = lerp(respawn_text.self_modulate, Color(1.0, 1.0, 1.0, 1.0), delta * transition_time)
		
	respawn_timer += delta
	if respawn_timer >= 1.0:
		respawn_time -= 1
		respawn_time_label.text = str(respawn_time)
		respawn_timer = 0.0
	if respawn_time == 0:
		respawn_text_label.visible = false
		respawn_time_label.visible = false
		buttons_h_box_container.visible = true
