class_name VFXManager
extends Node3D

@export var thruster_fx: VFXScene
@export var damage_fx: Node3D
@export var explosion_fx: VFXScene

func _ready() -> void:
	thruster_fx.visible = false
	damage_fx.visible = false
	explosion_fx.visible = false

func show_thruster_fx(active: bool) -> void:
	if thruster_fx:
		thruster_fx.emit(true)
		thruster_fx.visible = active

func show_damage_fx(active: bool) -> void:
	if damage_fx:
		damage_fx.visible = active

func show_explosion_fx(active: bool) -> void:
	if explosion_fx:
		explosion_fx.visible = active
