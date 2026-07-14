extends Node3D


@export_category("Configuration")
@export var spread_delay: float = 2.0
@export var spread_speed: float = 1.5
@export var decal_max_size: float = 2.0

@onready var decal: Decal = $Decal

var triggered: bool = false
var spread_timer: float = 0.0


func show_decal() -> void:
	decal.visible = true
	triggered = true
	
func _process(delta: float) -> void:
	if triggered:
		spread_timer += delta
	
	if spread_timer >= spread_delay:
		decal.size.x = lerp(decal.size.x, decal_max_size, delta * spread_speed)
		decal.size.z = lerp(decal.size.z, decal_max_size, delta * spread_speed)
