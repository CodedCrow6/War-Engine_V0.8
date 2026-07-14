class_name HitboxArea
extends Area3D

@export var area_name: StringName
@export var area_damage_multiplier: float = 0.5

signal damage_taken(area_name: StringName, factored_damage_amount: float)

func take_damage(damage_amount: float) -> void:
	var f := damage_amount * area_damage_multiplier
	damage_taken.emit(area_name, f)
