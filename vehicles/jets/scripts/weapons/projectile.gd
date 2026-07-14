class_name CannonProjectile
extends RigidBody3D


# ============================================================================
# EXPORTS
# ============================================================================
@export var damage: float = 25.0
@export var speed: float = 800.0
@export var max_range: float = 2000.0
@export var impact_effect: PackedScene
@export var tracer_particles: GPUParticles3D

# ============================================================================
# INTERNAL STATE
# ============================================================================
var distance_traveled: float = 0.0
var _last_position: Vector3 = Vector3.ZERO

func _ready():
	# Set initial velocity based on the forward direction of the spawn point
	# Godot Forward is -Z
	linear_velocity = -transform.basis.z * speed
	
	# Disable gravity for realistic ballistics at this speed (optional)
	gravity_scale = 0.0
	
	_last_position = global_transform.origin
	
	if tracer_particles:
		tracer_particles.emitting = true

func _physics_process(delta: float):
	# Update distance traveled for self-cleanup
	distance_traveled += linear_velocity.length() * delta
	
	# Self-destruct if out of range
	if distance_traveled > max_range:
		queue_free()
		
	# Optional: Raycast ahead for high-speed collision detection 
	# (prevents tunneling through thin objects)
	var space_state = get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(
		_last_position, 
		global_transform.origin, 
		1 # Collision mask
	)
	
	var result = space_state.intersect_ray(query)
	if result:
		_on_hit(result.collider, result.position, result.normal)
		
	_last_position = global_transform.origin

func _on_body_entered(body: Node):
	# Standard collision fallback
	var hit_pos = global_transform.origin
	var hit_normal = Vector3.UP # Default if normal isn't easily available from body_entered
	
	# Try to get a more accurate normal via raycast if possible, otherwise use generic logic
	_on_hit(body, hit_pos, hit_normal)

func _on_hit(target: Node, position: Vector3, normal: Vector3):
	# Apply damage if the target has a health system
	if target.has_method("apply_damage"):
		target.apply_damage(damage)
		
	# Spawn impact effect
	if impact_effect:
		var impact = impact_effect.instantiate()
		impact.global_transform.origin = position
		impact.look_at(position + normal, Vector3.UP)
		get_tree().root.add_child(impact)
		
	# Clean up projectile
	queue_free()

func _notification(what):
	if what == NOTIFICATION_PREDELETE:
		if tracer_particles:
			tracer_particles.emitting = false
