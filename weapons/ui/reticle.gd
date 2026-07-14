class_name Reticle
extends Node2D

@export var dot_color: Color = Color.RED
@export var dot_radius: float = 6.0

func _ready() -> void:
	queue_redraw()

func _draw() -> void:
	draw_circle(Vector2.ZERO, dot_radius, dot_color)	
