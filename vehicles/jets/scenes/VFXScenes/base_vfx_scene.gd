@abstract class_name VFXScene
extends Node3D

@export var emitter_1: GPUParticles3D
@export var emitter_2: GPUParticles3D
@export var emitters: Array[GPUParticles3D]

@onready var animation_player: AnimationPlayer = $AnimationPlayer

func _ready() -> void:
	if emitter_1 == null || animation_player == null: 
		return
	emit(false)

func emit(active: bool) -> void:
	if animation_player == null:
		return
	if active == true:
		for emitter in emitters:
			emitter.visible = true
		animation_player.play("emit")
	else:
		for emitter in emitters:
			emitter.visible = false
		animation_player.stop()
		
		
func restart_emitter() -> void:
	for emitter in emitters:
		emitter.restart()
