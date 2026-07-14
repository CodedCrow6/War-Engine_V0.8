extends Area3D

class_name Bullet

@export var damage: float = 10.0
@export var lifetime: float = 5.0
@export var speed: float = 1000.0
@export var _collision_mask: int = 1

var timer: float = 0.0
var velocity: Vector3 = Vector3.ZERO

func fire(owner_plane: PlaneController):
	owner = owner_plane
	velocity = owner_plane.global_transform.basis.z * speed + owner_plane.linear_velocity
	global_transform.origin = owner_plane.global_position
	timer = lifetime

func _physics_process(delta: float):
	timer -= delta
	if timer <= 0:
		queue_free()
		return
		
	var travel: Vector3 = velocity * delta
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position, global_position + travel, collision_mask)
	query.exclude = [owner] # Exclude owner from collision
	
	var result: Dictionary = space_state.intersect_ray(query)
	if result:
		var collider: Node = result.collider
		if collider.has_method("apply_damage"):
			collider.apply_damage(damage)
		queue_free()
	else:
		global_position += travel
