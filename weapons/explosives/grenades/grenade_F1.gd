class_name GrenadeF1
extends RigidBody3D

# ─────────────────────────────────────────────────────────────
#  GrenadeF1 — Soviet F1 Fragmentation Grenade
#  Projectile node that handles:
#    - Fuse countdown (with cooking support — fuse starts ticking on arm)
#    - Physics bounce / rolling via RigidBody3D
#    - Sphere + LOS damage pass on detonation
#    - Blast / fragment audio & VFX hooks
#    - Damage currently routed directly to VitalsManager.
#      When HitboxArea system is wired up, replace the section
#      marked TODO:HITBOX with area-signal calls instead.
# ─────────────────────────────────────────────────────────────

signal detonated(position: Vector3)

# ── Fuse ────────────────────────────────────────────────────
## Total fuse time in seconds (F1 real-world: 3.5–4 s)
@export var fuse_time: float = 4.0

# ── Throw physics ────────────────────────────────────────────
## Upward bias added to the throw direction to compensate for gravity
@export var throw_arc_bias: float = 0.15
## Spin applied on throw (feels physical, helps with tumbling audio)
@export var throw_torque: float = 6.0

# ── Damage ───────────────────────────────────────────────────
## Lethal radius — full damage up to this distance
@export var lethal_radius: float = 5.0
## Casualty radius — damage falls off from lethal_radius to this distance
@export var casualty_radius: float = 15.0
## Maximum damage dealt at point-blank range
@export var damage_max: float = 200.0
## Minimum damage dealt at the edge of casualty_radius
@export var damage_min: float = 10.0
## Physics layer mask used when raycasting for LOS to targets
@export_flags_3d_physics var los_collision_mask: int = 1

# ── Bounce audio ────────────────────────────────────────────
@export var bounce_sound: AudioStream
## Minimum impact speed (m/s) to play a bounce sound
@export var bounce_speed_threshold: float = 1.0

# ── VFX / Audio ──────────────────────────────────────────────
## Explosion VFX PackedScene — instantiated at detonation position
@export var explosion_vfx_scene: PackedScene
@export var explosion_sound: AudioStream

# ── Internal state ───────────────────────────────────────────
var _fuse_timer: float = 0.0
var _armed: bool = false        # True once the pin is pulled and grenade is thrown
var _detonated: bool = false

@onready var _audio: AudioStreamPlayer3D = $AudioStreamPlayer3D


# ─────────────────────────────────────────────────────────────
#  Public API
# ─────────────────────────────────────────────────────────────

## Called by GrenadeController when the pin is pulled.
## Cooking starts the fuse immediately; if the grenade is thrown
## 2 s later, it detonates 2 s after landing.
func arm() -> void:
	_armed = true
	_fuse_timer = fuse_time


## Called by GrenadeController to launch the grenade into the world.
## [impulse] should already account for player velocity inheritance.
func throw_grenade(impulse: Vector3) -> void:
	# Apply arc bias to the horizontal throw so it arcs naturally
	var biased = impulse
	biased.y += impulse.length() * throw_arc_bias
	apply_central_impulse(biased)
	# Random spin for tumble effect
	apply_torque_impulse(Vector3(
		randf_range(-1.0, 1.0),
		randf_range(-0.2, 0.2),
		randf_range(-1.0, 1.0)
	) * throw_torque)


## Returns how many seconds of fuse remain (useful for UI / audio pitch)
func get_fuse_remaining() -> float:
	return _fuse_timer


# ─────────────────────────────────────────────────────────────
#  Godot callbacks
# ─────────────────────────────────────────────────────────────

func _ready() -> void:
	# Connect bounce detection
	body_entered.connect(_on_body_entered)
	contact_monitor = true
	max_contacts_reported = 4


func _physics_process(delta: float) -> void:
	if not _armed or _detonated:
		return
	_fuse_timer -= delta
	if _fuse_timer <= 0.0:
		_detonate()


# ─────────────────────────────────────────────────────────────
#  Bounce sound
# ─────────────────────────────────────────────────────────────

func _on_body_entered(body: Node) -> void:
	if _detonated:
		return
	var impact_speed := linear_velocity.length()
	if impact_speed >= bounce_speed_threshold and bounce_sound and _audio:
		_audio.stream = bounce_sound
		# Scale volume by impact speed (feels physical)
		_audio.volume_db = lerp(-12.0, 0.0, clampf(impact_speed / 10.0, 0.0, 1.0))
		_audio.play()


# ─────────────────────────────────────────────────────────────
#  Detonation
# ─────────────────────────────────────────────────────────────

func _detonate() -> void:
	if _detonated:
		return
	_detonated = true

	var origin := global_position

	# ── VFX ──────────────────────────────────────────────────
	if explosion_vfx_scene:
		var vfx: Node3D = explosion_vfx_scene.instantiate()
		get_tree().current_scene.add_child(vfx)
		vfx.global_position = origin

	# ── Audio ─────────────────────────────────────────────────
	if explosion_sound:
		# Detach audio so it survives this node being freed
		var audio_pos := AudioStreamPlayer3D.new()
		get_tree().current_scene.add_child(audio_pos)
		audio_pos.global_position = origin
		audio_pos.stream = explosion_sound
		audio_pos.play()
		# Auto-free after playback
		audio_pos.finished.connect(audio_pos.queue_free)

	# ── Damage pass ──────────────────────────────────────────
	_apply_fragment_damage(origin)

	emit_signal("detonated", origin)
	queue_free()


func _apply_fragment_damage(origin: Vector3) -> void:
	# 1. Gather all physics bodies within casualty_radius
	var space := get_world_3d().direct_space_state
	var sphere_params := PhysicsShapeQueryParameters3D.new()
	var sphere_shape := SphereShape3D.new()
	sphere_shape.radius = casualty_radius
	sphere_params.shape = sphere_shape
	sphere_params.transform = Transform3D(Basis(), origin)
	sphere_params.collision_mask = los_collision_mask
	sphere_params.exclude = [self]

	var results := space.intersect_shape(sphere_params, 32)

	for result in results:
		var collider: Object = result.collider
		if not collider:
			continue

		# 2. Walk up to the root body (handles hitbox child areas)
		var target_body := _get_root_body(collider)
		if not target_body:
			continue

		var target_pos: Vector3 = target_body.global_position

		# 3. Distance falloff
		var dist: float = origin.distance_to(target_pos)
		if dist > casualty_radius:
			continue

		# 4. Line-of-sight check between grenade origin and target centre
		if not _has_los(origin, target_pos, target_body):
			continue

		# 5. Calculate damage
		var damage := _calculate_damage(dist)

		# ── TODO:HITBOX ───────────────────────────────────────
		# When the HitboxArea system is wired up, replace the block
		# below with a signal call to the appropriate HitboxArea:
		#
		#   var hitbox: HitboxArea = target_body.find_child("HitboxArea_Torso")
		#   if hitbox:
		#       hitbox.emit_signal("hit_registered", &"torso", {
		#           "damage": damage,
		#           "type": &"fragment",
		#           "origin": origin
		#       })
		# ─────────────────────────────────────────────────────

		# Direct VitalsManager call (temporary, matches current architecture)
		var vitals: Node = target_body.find_child("VitalsManager", true, false)
		if vitals and vitals.has_method("apply_damage"):
			vitals.apply_damage(damage, &"fragment", origin)


func _has_los(from: Vector3, to: Vector3, exclude_body: Object) -> bool:
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(from, to)
	ray.collision_mask = los_collision_mask
	ray.exclude = [self, exclude_body]
	var hit := space.intersect_ray(ray)
	# If nothing was hit between us and the target, we have LOS
	return hit.is_empty()


func _calculate_damage(distance: float) -> float:
	if distance <= lethal_radius:
		return damage_max
	var t := (distance - lethal_radius) / (casualty_radius - lethal_radius)
	# Exponential falloff feels more like fragmentation than linear
	return lerp(damage_max, damage_min, t * t)


func _get_root_body(node: Object) -> Node3D:
	# Walk up the tree to find the owning CharacterBody3D or RigidBody3D
	var current: Node = node as Node
	while current:
		if current is CharacterBody3D or current is RigidBody3D:
			return current as Node3D
		current = current.get_parent()
	return null
