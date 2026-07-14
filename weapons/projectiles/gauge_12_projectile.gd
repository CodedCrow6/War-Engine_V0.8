class_name ProjectileGauge12
extends RigidBody3D

@export var caliber: StringName = "Shotgun"
@export var damage: float = 50.0
@export var speed: float = 10.00

@export var max_life_time: float = 5.0
@export var impact_scene: PackedScene
@export var force_direction: Vector3 = Vector3(0.0, 0.0, -1.0)
@export var debug_enabled: bool = false
@export var debug_update_interval: float = 5.0

var raycasts: Array[RayCast3D]

var life_timer: float = 0.0
var update_timer: float = 0.0
var _body_entered: bool = false
var body_type: String = ""
var body_name: String = ""

var _previous_position: Vector3
var _has_fired: bool = false
var instigator: Node = null

func _ready() -> void:
	# Wait one physics frame so global_transform is fully resolved
	await get_tree().physics_frame
	
	for child in get_children():
		if child is RayCast3D:
			raycasts.append(child)
			
	# Set velocity directly along local -Z (forward) of the projectile
	# global_transform.basis * force_direction converts local -Z to global direction
	linear_velocity = global_transform.basis * force_direction * speed
	
	_previous_position = global_position
	_has_fired = true
	
	if debug_enabled:
		print("Projectile Ready - Global Pos: ", global_position)
		print("Projectile Ready - Forward (-Z): ", -global_transform.basis.z)
		print("Projectile Ready - Velocity: ", linear_velocity)


func _physics_process(delta: float) -> void:
	if not _has_fired:
		return
	
	# --- BACKUP RAYCAST TUNNELING CHECK ---
	_raycast_tunnel_check()
	
	# Store position for next frame's raycast
	_previous_position = global_position
	
	if debug_enabled:
		update_timer += delta
		if update_timer >= debug_update_interval:
			_debug_print(_body_entered, body_type, body_name, global_position, global_transform)
			update_timer = 0.0
	
	# Increment life_timer
	life_timer += delta
	
	# Remove bullet from scene tree if max life time reached
	if life_timer >= max_life_time:
		queue_free()


func _raycast_tunnel_check() -> void:
	"""Cast a ray from previous position to current position to catch missed collisions."""
	var travel_distance := _previous_position.distance_to(global_position)
	
	if travel_distance < 0.001:
		return
	
	var query := PhysicsRayQueryParameters3D.new()
	query.from = _previous_position
	query.to = global_position
	query.collision_mask = collision_mask
	query.exclude = [self.get_rid()]
	
	var space_state := get_world_3d().direct_space_state
	var result := space_state.intersect_ray(query)
	
	if result.is_empty():
		return
	
	var collider := result.collider as Node
	if collider == null:
		return
	
	_process_hit(collider, result.position, result.normal)


func _process_hit(body: Node, hit_position: Vector3, hit_normal: Vector3) -> void:
	"""Handle collision logic for both rigidbody and raycast hits."""
	if _body_entered:
		return
	
	_body_entered = true
	body_name = body.name
	
	# Stop bullet
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	
	# Handle Character Collisions
	if body.is_in_group("Characters"):
		body_type = "Characters"
		if body.has_method("take_damage"):
			body.take_damage(damage, instigator)
		else:
			var root_node = body.get_parent()
			if root_node and root_node.has_method("take_damage"):
				root_node.take_damage(damage, instigator)
	
	# Handle Impactable objects collisions
	elif body.is_in_group("ImpactableObjects"):
		body_type = "ImpactableObject"
		var root_node = body.get_parent()
		if root_node and root_node.has_method("is_impactable"):
			root_node.is_impactable(impact_scene)
	
	# Spawn impact effect at hit position
	if impact_scene:
		var impact = impact_scene.instantiate()
		get_tree().current_scene.add_child(impact)
		impact.global_position = hit_position
		impact.look_at(hit_position + hit_normal, Vector3.UP)
	
	queue_free()
	_debug_print(_body_entered, body_type, body_name)


func _on_body_entered(body: Node) -> void:
	_process_hit(body, global_position, -global_transform.basis.z)


func _debug_print(entered: bool, _type: String, _name: String, pos: Vector3 = global_position, trans: Transform3D = global_transform) -> void:
	print("Projectile : body_entered = " + str(entered))
	print("Projectile : body_type = " + _type)
	print("Projectile : body_name = " + _name)
	print("Projectile : position = " + str(pos))
	print("Projectile : transform = " + str(trans))
