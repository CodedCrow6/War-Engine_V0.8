# [War-Engine_v0.7-20260625] Project Context File: .gd

## res://

### weapons

#### base_classes

**magazine.gd**
```gdscript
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

```

**throwable_explosives.gd**
```gdscript
@abstract class_name ThrowableExplosive
extends Node3D

@export var effect_fragmentation_range: Vector2 = Vector2(0.0, 30.0) ## Definate fragmentation damage within this range
@export var lower_effective_fragmentation_range: Vector2 = Vector2(31.0, 70.0) ## Potential Stray Fragment damage in this range

func _ready() -> void:
	

```

**weapon.gd**
```gdscript
@abstract class_name Weapon
extends Node3D

enum FireMode { AUTO, SEMI_AUTO }

# ══════════════════════════════════════════════════════════════════════════════
# Configuration
# ══════════════════════════════════════════════════════════════════════════════

@export_category("General")
@export var weapon_name: StringName
@export var max_ammo: int = 30

@export_category("Handling")
@export var base_position: Vector3
@export var aim_position: Vector3
@export var aim_speed: float = 5.0

@export var fire_mode: FireMode = FireMode.SEMI_AUTO
@export var can_toggle_fire_mode: bool = true
@export var fire_time: float = 0.12
@export var reload_time: float = 1.65

@export_category("Check Magazine")
@export var check_anim_time: float = 3.1
@export var wait_interval: float = 1.0

@export_category("Node References")
@export var animation_tree: AnimationTree
@export var fire_sound_fx_player: AudioStreamPlayer3D
@export var muzzle: Node3D

@export_category("Assets")
@export var projectile_scene: PackedScene
@export var muzzle_flash_scene: PackedScene

@export_category("SoundFx")
@export var fire_sound_array: Array[AudioStream]

@export_category("Magazine")
@export var magazine_scene: PackedScene

@export var is_melee: bool = false

# ══════════════════════════════════════════════════════════════════════════════
# Runtime State
# ══════════════════════════════════════════════════════════════════════════════

var current_ammo: int = 0
var magazine: Magazine
var muzzle_flash: Node3D

# Animation flags
var is_fire: bool = false
var is_fire_single: bool = false
var is_reload: bool = false
var is_insert_shell: bool = false
var is_reload_finished: bool = false
var is_cock_weapon: bool = false
var is_attach_mag: bool = false
var is_check_mag: bool = false
var is_inspecting: bool = false
var is_inspecting_back: bool = false

# Timers
var fire_timer: float = 0.0
var reload_timer: float = 0.0

# Semi-auto logic
var trigger_released: bool = true

# Check mag
var check_mag_timer: float = 0.0

signal ammo_changed(current: int, max: int)
signal fire_mode_changed(mode: FireMode)

# ══════════════════════════════════════════════════════════════════════════════
# Lifecycle
# ══════════════════════════════════════════════════════════════════════════════
func _ready() -> void:
	if fire_sound_array.size() > 0:
		_init_sound_fx()
	
	if magazine_scene:
		magazine = magazine_scene.instantiate()
		var mag_bone = find_child("MagazineMarker", true)
		if mag_bone:
			add_child(magazine)
			_insert_mag()
			
	if muzzle_flash_scene:
		muzzle_flash = muzzle_flash_scene.instantiate()
		if muzzle:
			muzzle.add_child(muzzle_flash)
			muzzle_flash.position = muzzle.position
		else:
			push_warning("Weapon: Muzzle node is not assigned!")
	
	if animation_tree:
		animation_tree.advance_expression_base_node = get_path()

func _insert_mag() -> void:
	if magazine:
		current_ammo = magazine.current_ammo_count
		
func _physics_process(delta: float) -> void:
		# Handle fire timer cooldown
		if is_fire or is_fire_single:
			_handle_fire_timing(delta)
		
		# Handle reload timer
		if is_reload:
			_handle_reload_timing(delta)
		
		# Handle Check Mag
		if is_check_mag:
			check_mag_timer += delta
		
		if check_mag_timer >= check_anim_time:
			is_check_mag = false
			check_mag_timer = 0.0

# ══════════════════════════════════════════════════════════════════════════════
# Input & Control
# ══════════════════════════════════════════════════════════════════════════════

func fire(is_trigger_held: bool = false) -> void:
	if current_ammo <= 0:
		return
		
	# If currently cooling down from last shot, don't fire
	if is_fire:
		return

	# Semi-auto logic
	if fire_mode == FireMode.SEMI_AUTO:
		if not trigger_released:
			return
		trigger_released = false
	
	# Auto logic: If trigger is not held, don't fire (unless it's semi-auto which handles its own release check)
	if fire_mode == FireMode.AUTO and not is_trigger_held:
		return

	# Actually fire
	_execute_shot()

func release_trigger() -> void:
	"""Call this from your WeaponManager/PlayerController when fire input is released."""
	trigger_released = true

func toggle_fire_mode() -> void:
	"""Toggle between AUTO and SEMI_AUTO."""
	if not can_toggle_fire_mode:
		return
	
	var old_mode = fire_mode
	fire_mode = FireMode.AUTO if fire_mode == FireMode.SEMI_AUTO else FireMode.SEMI_AUTO
	
	if old_mode != fire_mode:
		fire_mode_changed.emit(fire_mode)
		print("Fire mode switched to: ", _get_fire_mode_name())

# ══════════════════════════════════════════════════════════════════════════════
# Internal: Firing Mechanics
# ══════════════════════════════════════════════════════════════════════════════

@abstract func _handle_fire_timing(delta: float) -> void

func _execute_shot() -> void:
	# Select the correct firing animation based on fire mode
	match fire_mode:
		FireMode.AUTO:
			is_fire = true
			is_fire_single = false

		FireMode.SEMI_AUTO:
			is_fire = false
			is_fire_single = true
	_flash_muzzle()
	_spawn_projectile()
	_play_sound_fx("fire")

	# Decrement ammo
	current_ammo -= 1
	ammo_changed.emit(current_ammo, max_ammo)

func _spawn_projectile() -> void:
	if projectile_scene and muzzle:
		var projectile = projectile_scene.instantiate()
		projectile.instigator = get_tree().get_first_node_in_group("Player")
		get_tree().current_scene.add_child(projectile)
		projectile.global_transform = muzzle.global_transform
	elif not muzzle:
		push_error("Weapon: Cannot spawn projectile, Muzzle node is null!")

func _flash_muzzle() -> void:
	if muzzle_flash:
		muzzle_flash.emit()

# ══════════════════════════════════════════════════════════════════════════════
# Internal: Reload Mechanics
# ══════════════════════════════════════════════════════════════════════════════

@abstract func reload() -> void

@abstract func _handle_reload_timing(delta: float) -> void

# ══════════════════════════════════════════════════════════════════════════════
# Check Magazine Logic
# ══════════════════════════════════════════════════════════════════════════════

func check_mag() -> void:
	if is_fire == false and is_reload == false:
		is_check_mag = true
# ══════════════════════════════════════════════════════════════════════════════
# SoundFx
# ══════════════════════════════════════════════════════════════════════════════

func _init_sound_fx() -> void:
	var randomizer: AudioStreamRandomizer = AudioStreamRandomizer.new()
	var index: int = 0
	for stream in fire_sound_array:
		randomizer.add_stream(index, stream)
		index += 1
		
	if fire_sound_fx_player:
		fire_sound_fx_player.stream = randomizer
		fire_sound_fx_player.max_distance = 600.00
		fire_sound_fx_player.max_polyphony = 6
		fire_sound_fx_player.max_db = 4.0
		
	randomizer.random_pitch_semitones = 3.0
	randomizer.random_volume_offset_db = 1.5

func _play_sound_fx(stream_name: StringName) -> void:
	match stream_name:
		"fire":
			fire_sound_fx_player.play()

# ══════════════════════════════════════════════════════════════════════════════
# Helpers
# ══════════════════════════════════════════════════════════════════════════════

func _get_fire_mode_name() -> String:
	match fire_mode:
		FireMode.AUTO: return "AUTO"
		FireMode.SEMI_AUTO: return "SEMI-AUTO"
		_: return "UNKNOWN"

```

#### explosives

##### grenades

**grenade_F1.gd**
```gdscript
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

```

**grenade_physics_scene.gd**
```gdscript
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

```

**ms_f_1_grenade.gd**
```gdscript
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

```

#### guns

**ms_mp_7.gd**
```gdscript
extends Weapon

func _handle_fire_timing(delta: float) -> void:
	fire_timer += delta
	if fire_timer >= fire_time:
		is_fire = false
		fire_timer = 0.0

func _handle_reload_timing(delta: float) -> void:
	reload_timer += delta
	if reload_timer >= reload_time:
		is_reload = false
		reload_timer = 0.0
		current_ammo = max_ammo

func reload() -> void:
	if current_ammo < max_ammo:
		is_reload = true
		current_ammo = max_ammo 

```

**ms_svd.gd**
```gdscript
extends Weapon

func _handle_fire_timing(delta: float) -> void:
	fire_timer += delta
	if fire_timer >= fire_time:
		is_fire = false
		fire_timer = 0.0

func _handle_reload_timing(delta: float) -> void:
	reload_timer += delta
	if reload_timer >= reload_time:
		is_reload = false
		reload_timer = 0.0
		current_ammo = max_ammo

func reload() -> void:
	if current_ammo < max_ammo:
		is_reload = true
		current_ammo = max_ammo 

```

**wp_mk_18_AR.gd**
```gdscript
class_name Weapon_MK18
extends Weapon

# ══════════════════════════════════════════════════════════════════════════════
# Abstract method implementations
# ══════════════════════════════════════════════════════════════════════════════
	
func _handle_reload_timing(delta: float) -> void:
	reload_timer += delta
	if reload_timer >= reload_time:
		is_reload = false
		reload_timer = 0.0
		current_ammo = max_ammo

func _handle_fire_timing(delta: float) -> void:
	fire_timer += delta
	if fire_timer >= fire_time:
		is_fire = false
		fire_timer = 0.0
		
func reload() -> void:
	if current_ammo < max_ammo:
		is_reload = true
		current_ammo = max_ammo 

```

**wp_remington_870_SG.gd**
```gdscript
class_name Weapon_Remington870
extends Weapon

@export_category("SoundFx")
@export var insert_shell_player: AudioStreamPlayer3D
@export var shell_time: float = 1.0

var shell_timer: float = 0.0

func _handle_reload_timing(delta: float) -> void:
	reload_timer += delta
	var total_insert_time: float = (max_ammo - current_ammo) * shell_time
	if reload_timer >= reload_time:
		shell_timer += delta
		is_insert_shell = true
	
	if shell_timer > total_insert_time:
		is_insert_shell = false
		is_reload = false

func _handle_fire_timing(delta: float) -> void:
	fire_timer += delta
	if fire_timer >= fire_time:
		is_fire = false
		fire_timer = 0.0
		
func reload() -> void:
	if current_ammo < max_ammo:
		is_reload = true
		current_ammo = max_ammo 
		
func _play_insert_shell_sound() -> void:
	if insert_shell_player:
		insert_shell_player.play()

```

#### magazines

**mp_7_magazine.gd**
```gdscript
extends Node3D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

```

#### projectiles

**gauge_12_projectile.gd**
```gdscript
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

```

**rifle_projectile.gd**
```gdscript
class_name Projectile
extends RigidBody3D

@export var caliber: StringName = "Rifle"
@export var damage: float = 25.0
@export var speed: float = 500.0
@export var max_life_time: float = 5.0
@export var raycast_enabled: bool = false
@export var impact_scene: PackedScene
@export var force_direction: Vector3 = Vector3(0.0, 0.0, 1.0)
@export var debug_enabled: bool = false
@export var debug_update_interval: float = 5.0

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
	if raycast_enabled:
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

```

#### ui

**reticle.gd**
```gdscript
class_name Reticle
extends Node2D

@export var dot_color: Color = Color.RED
@export var dot_radius: float = 6.0

func _ready() -> void:
	queue_redraw()

func _draw() -> void:
	draw_circle(Vector2.ZERO, dot_radius, dot_color)	

```

