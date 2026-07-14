class_name Grenade_F1
extends Node3D

@export_category("Configuration")
@export var explosive_name: StringName

@export var fuse_time_range: Vector2 = Vector2(3.0, 4.2) ## X: low end, Y High end
@export var damage_range: float = 30.00 
@export var damage_amount: float = 100.00

@export_category("References")
@export var explosion_vfx: VFXScene
@export var damage_radius_shape_cast: ShapeCast3D

# Animation flags
var is_grenade_ready_high: bool = false
var is_grenade_ready_low: bool = false
var is_grenade_reset: bool = false
var is_inspecting: bool = false
var is_inspecting_back: bool = false
var is_fire: bool = false

var trigger_released: bool = false
var fuse_timer: float = 0.0
var is_exploded: bool = false


func fire(_is_trigger_held: bool) -> void:
	# If currently cooling down from last shot, don't fire
	if is_fire:
		return
	
	is_grenade_ready_high = true

func _physics_process(delta: float) -> void:
	if is_grenade_ready_high && trigger_released:
		_execute_shot()
	
	if Input.is_action_just_pressed("aim") && is_grenade_ready_high && trigger_released == false:
		_reset_grenade()
		
		
	if is_fire:
		fuse_timer += delta
	
	var fuse_time: float = randf_range(fuse_time_range.x, fuse_time_range.y)
	
	if fuse_timer >= fuse_time:
		if explosion_vfx:
			explosion_vfx.emit(true)
			is_exploded = true
	
	if is_exploded == true:
		_check_damage_radius()

func _check_damage_radius() -> void:
	var shape_cast = damage_radius_shape_cast
	if shape_cast.is_colliding():
		var colliders: Array[PhysicsBody3D]
		var collider_count: int = shape_cast.get_collision_count()
		for collider in range(collider_count):
			colliders.append(shape_cast.get_collider(collider))
		
		if colliders:
			for collider in colliders:
				if collider.is_in_group("Characters"):
					if collider.has_method("take_damage"):
						collider.take_damage(damage_amount)
					else:
						var collider_parent = collider.get_parent()
						if collider_parent && collider_parent.has_method("take_damage"):
							collider_parent.take_damage(damage_amount)
func _reset_grenade() -> void:
	is_grenade_reset = true
	is_grenade_ready_high = false
	
func _execute_shot() -> void:
	is_fire = true

func release_trigger() -> void:
	"""Call this from your WeaponManager/PlayerController when fire input is released."""
	trigger_released = true
