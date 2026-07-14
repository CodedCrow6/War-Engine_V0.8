class_name UIAudioManager
extends Node

@export_category("Configuration")
@export var mouse_entered_sfx: AudioStream
@export var pressed_sfx: AudioStream

@onready var audio_player: AudioStreamPlayer = $AudioStreamPlayer

func _ready() -> void:
	if audio_player == null:
		audio_player = find_child("AudioStreamPlayer")

func play_audio(sfx_name: StringName) -> void:
	match sfx_name:
		"mouse_entered" : _set_stream(mouse_entered_sfx)
		"pressed" : _set_stream(pressed_sfx)

func _set_stream(stream: AudioStream) -> void:
	audio_player.stream = stream
	audio_player.play()
