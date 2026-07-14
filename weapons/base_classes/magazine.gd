@abstract class_name Magazine
extends Node3D

@export_category("Configuration")
@export var projectile_scene: PackedScene
@export var max_ammo_count: int = 30.0

@onready var magazine_mesh: MeshInstance3D = $MagazineMesh
@onready var bullet_mesh: MeshInstance3D = $BulletMesh
@onready var bullet_position: Marker3D = $BulletPosition

var current_ammo_count: int = 30.0

func _ready() -> void:
	if current_ammo_count > 0:
		bullet_mesh.global_position = bullet_position.global_position
		show_round()

func _update_ammo_count(value: int) -> void:
	current_ammo_count += value
	clamp(current_ammo_count, 0, max_ammo_count)

func show_round() -> void:
	bullet_mesh.visible = true

func hide_round() -> void:
	bullet_mesh.visible = false
