class_name MuzzleFlash
extends Node3D

@onready var particle_array: Array[GPUParticles3D]
@onready var light: OmniLight3D

@export_category("Configuration")
@export var light_time: float = 0.2

var light_timer: float = 0.0
var light_active: bool = false


func _ready() -> void:
	init()

func init() -> void:
	for child in get_children():
		if child is GPUParticles3D:
			particle_array.append(child)
		if child is OmniLight3D:
			light = child 

func emit() -> void:
	if particle_array.size() > 0 && light != null:
		for particle in particle_array:
			particle.restart()
		light.visible = true
		light_active = true

func _process(delta: float) -> void:
	if light_active == true:
		light_timer += delta
	
	if light_timer >= light_time:
		light.visible = false
		light_active = false
		light_timer = 0.0
