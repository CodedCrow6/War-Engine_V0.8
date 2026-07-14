@abstract class_name ThrowableExplosive
extends Node3D

@export var effect_fragmentation_range: Vector2 = Vector2(0.0, 30.0) ## Definate fragmentation damage within this range
@export var lower_effective_fragmentation_range: Vector2 = Vector2(31.0, 70.0) ## Potential Stray Fragment damage in this range

func _ready() -> void:
	
