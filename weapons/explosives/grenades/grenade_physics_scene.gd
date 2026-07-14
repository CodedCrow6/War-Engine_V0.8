class_name GrenadePhysicsBody
extends RigidBody3D

@export_category("Configuration")
@export var max_damage: float = 200.00
@export var damage_range: float = 4.0
@export var fuse_time: Vector2 = Vector2(3.0, 4.2)

@export var explosion_sfx: VFXScene

@onready var shape_cast: ShapeCast3D = $DamageRadiusShapeCast

var _fuse_time: float = 0.0
var fuse_timer: float = 0.0
var is_activated: bool = false
var is_released: bool = false

func _process(delta: float) -> void:
	if is_released:
		fuse_timer += delta
	
	_fuse_time = randf_range(fuse_time.x, fuse_time.y)
	if fuse_timer > _fuse_time:
		_explode()
		
func _explode() -> void:
	if explosion_sfx:
		if explosion_sfx.has_method("emit"):
			emit()

func _check_collision() -> void:
	if shape_cast.is_colliding():
		var num_colliders:= shape_cast.get_collision_count()
		for collision in range(num_colliders):
			var collider = shape_cast.get_collider(collision)
			if collider.is_in_group("Characters"):
				if collider.has_method("take_damage"):
					collider.take_damage(max_damage)

func 
