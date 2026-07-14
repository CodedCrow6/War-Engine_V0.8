class_name Missile
extends RigidBody3D


@export var speed: float = 300.0
@export var damage: float = 50.0
@export var explosion_scene: PackedScene
@export var lifetime: float = 10.0

var target: Target
var timer: float = 0.0
var exploded: bool = false

func launch(owner_plane: PlaneController, target_obj: Target):
	owner = owner_plane
	target = target_obj
	timer = lifetime
	linear_velocity = -global_transform.basis.z * speed

func _physics_process(delta: float):
	if exploded: return
	
	timer -= delta
	if timer <= 0:
		explode()
		return
		
	if target and !target.plane.dead:
		track_target(delta)
		
	# Simple collision check via raycast for high speed
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position, global_position + linear_velocity.normalized() * speed * delta)
	var result: Dictionary = space_state.intersect_ray(query)
	
	if result:
		var collider: Node = result.collider
		if collider != owner:
			if collider.has_method("apply_damage"):
				collider.apply_damage(damage)
			explode()

func track_target(delta: float):
	var target_pos: Vector3 = Utilities.first_order_intercept(global_position, linear_velocity, speed, target.position, target.velocity)
	var dir: Vector3 = (target_pos - global_position).normalized()
	var current_dir: Vector3 = global_transform.basis.z
	
	var turn_rate: float = 2.0 * delta # Adjust for G-force feel
	var new_dir: Vector3 = current_dir.slerp(dir, turn_rate).normalized()
	global_transform.basis = Basis.looking_at(new_dir + global_position, Vector3.UP)
	linear_velocity = new_dir * speed

func explode():
	if exploded: return
	exploded = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	set_deferred("freeze", true)
	
	if explosion_scene:
		var _exp: VFXScene = explosion_scene.instantiate()
		_exp.global_transform = global_transform
		_exp.emit(true)
		get_tree().root.add_child(_exp)
		
		
	queue_free()
