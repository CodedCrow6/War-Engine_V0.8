class_name ScenarioResource
extends Resource

const PLAYER_SCENE: PackedScene = preload("res://player/controller/player_controller.tscn")
@export var enemy_entities: Array[EntityResource]
@export var player_position: Vector3 = Vector3(0.0,0.0,0.0)

var parent: BaseGameScene
var enemies: Array[CharacterBody3D]
var player: PlayerController

func _init_entities() -> void:
	for entity in enemy_entities:
		var e = entity.entity_scene.instantiate()
		e.global_position = entity.entity_pos
		e.global_rotation = entity.entity_rot
		e.health = entity.entity_health
		enemies.append(e)
		parent.add_child(e)
	
	player = PLAYER_SCENE.instantiate() as PlayerController
	if player:
		if player_position:
			player.global_position = player_position
			parent.add_child(player)
