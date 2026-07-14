extends CharacterBody3D

var health: float = 100.00
var target: CharacterBody3D
var is_alive: bool = true

const ONESHOT := AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE

@export var move_speed: float = 3.5
@export var stopping_distance: float = 1.5
@export var path_update_interval: float = 0.2
@export var attack_damage: float = 15.0
@export var attack_cooldown: float = 1.0
@export var attack_range: float = 2.0
@export var call_time_interval: float = 5.0
@export var eat_anim_interval: float = 1.5
@export var die_anim_duration: float = 3.0

# --- WANDER SETTINGS ---
@export var wander_radius: float = 10.0        # How far from spawn/home the AI can wander
@export var wander_interval_min: float = 2.0   # Min seconds between picking new wander points
@export var wander_interval_max: float = 6.0     # Max seconds between picking new wander points
@export var wander_idle_chance: float = 0.3    # Chance to idle instead of wander (0-1)

# --- PACK ALERT SETTINGS --- #
@export var pack_alert_radius: float = 20.0
@export var can_alert_pack: bool = true

# --- References --- #
@onready var health_label: Label3D = $HealthValueLabel3D
@onready var animation_tree: AnimationTree = $AnimationTree
@onready var blood_spray: BloodSprayVFX = $VfxManager/BloodSpray
@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var audio_player: AudioStreamPlayer3D = $AudioStreamPlayer3D
@onready var blood_pool: Node3D = $VfxManager/BloodPool

var path_update_timer: float = 0.0
var attack_timer: float = 0.0
var call_timer: float = 0.0
var eat_anim_timer: float = 0.0
var is_eating: bool = false
var distance_to_target: float

# Wander state
var _home_position: Vector3
var _wander_timer: float = 0.0
var _wander_interval: float = 0.0
var _is_wandering: bool = false


func _ready() -> void:
	add_to_group("Raptors")
	
	nav_agent.velocity_computed.connect(_on_velocity_computed)
	nav_agent.navigation_finished.connect(_on_navigation_finished)
	nav_agent.path_changed.connect(_on_path_changed)
	
	_home_position = global_position
	_pick_new_wander_interval()


func _physics_process(delta: float) -> void:
	attack_timer += delta
	call_timer += delta
	
	var ran_range := randf_range(-1.0, 1.0)
	if call_timer >= call_time_interval + ran_range:
		audio_player.play()
		call_timer = 0.0
		
	if not target:
		# No target — wander around or idle
		is_eating = false
		_handle_wander(delta)
		return
	
	# Always face the target
	_look_at_target()
	
	# If target is dead, stop attacking and eat
	if not _is_target_alive():
		distance_to_target = global_position.distance_to(target.global_position)
		if distance_to_target <= attack_range:
			_start_eating(delta)
		else:
			# Corpse too far away — just stop
			velocity = velocity.move_toward(Vector3.ZERO, move_speed * delta * 2.0)
			move_and_slide()
			_update_animation(false)
		return
	
	# Target is alive — reset eating state
	is_eating = false
	eat_anim_timer = 0.0
	
	# Check if within attack range
	distance_to_target = global_position.distance_to(target.global_position)
	
	if distance_to_target <= attack_range:
		velocity = velocity.move_toward(Vector3.ZERO, move_speed * delta * 2.0)
		move_and_slide()
		_update_animation(false)
		_attack_target()
		return
	
	# Outside attack range — chase
	path_update_timer += delta
	if path_update_timer >= path_update_interval:
		path_update_timer = 0.0
		nav_agent.target_position = target.global_position
	
	if nav_agent.is_navigation_finished():
		return
	
	var next_position := nav_agent.get_next_path_position()
	var direction := global_position.direction_to(next_position)
	var desired_velocity := direction * move_speed
	
	if nav_agent.avoidance_enabled:
		nav_agent.velocity = desired_velocity
	else:
		velocity = desired_velocity
		move_and_slide()
		_update_animation(true)


func _handle_wander(delta: float) -> void:
	"""Randomly wander around the home position or idle in place."""
	_wander_timer += delta
	
	# Time to decide: wander or idle?
	if _wander_timer >= _wander_interval:
		_wander_timer = 0.0
		_pick_new_wander_interval()
		
		if randf() < wander_idle_chance:
			# Idle — stop moving
			_is_wandering = false
			velocity = velocity.move_toward(Vector3.ZERO, move_speed * delta * 2.0)
			move_and_slide()
			_update_animation(false)
			return
		else:
			# Pick a random point within wander radius and navigate there
			_is_wandering = true
			var random_offset := Vector3(
				randf_range(-wander_radius, wander_radius),
				0.0,  # Keep on same Y level
				randf_range(-wander_radius, wander_radius)
			)
			var wander_target := _home_position + random_offset
			
			# Clamp to wander radius (circular boundary)
			if wander_target.distance_to(_home_position) > wander_radius:
				var dir := _home_position.direction_to(wander_target)
				wander_target = _home_position + dir * wander_radius
			
			nav_agent.target_position = wander_target
	
	# If we're wandering, move toward the target point
	if _is_wandering and not nav_agent.is_navigation_finished():
		var next_position := nav_agent.get_next_path_position()
		var direction := global_position.direction_to(next_position)
		var desired_velocity := direction * move_speed
		
		# Face the direction we're walking
		var look_target := global_position + direction
		look_target.y = global_position.y
		if direction.length() > 0.01:
			look_at(look_target, Vector3.UP)
		
		if nav_agent.avoidance_enabled:
			nav_agent.velocity = desired_velocity
		else:
			velocity = desired_velocity
			move_and_slide()
			_update_animation(true)
	else:
		# Not wandering or reached destination — idle
		velocity = velocity.move_toward(Vector3.ZERO, move_speed * delta * 2.0)
		move_and_slide()
		_update_animation(false)


func _pick_new_wander_interval() -> void:
	_wander_interval = randf_range(wander_interval_min, wander_interval_max)


func _is_target_alive() -> bool:
	if not target:
		return false
	if "is_alive" in target:
		return target.is_alive
	return true


func _start_eating(delta: float) -> void:
	is_eating = true
	
	# Stop moving
	velocity = velocity.move_toward(Vector3.ZERO, move_speed * delta * 2.0)
	move_and_slide()
	_update_animation(false)
	
	# Loop the Eat OneShot animation
	eat_anim_timer += delta
	if eat_anim_timer >= eat_anim_interval:
		eat_anim_timer = 0.0
		if animation_tree:
			animation_tree.set("parameters/Eat/request", ONESHOT)


func _look_at_target() -> void:
	if not target:
		return
	var target_pos := target.global_position
	target_pos.y = global_position.y
	look_at(target_pos, Vector3.UP)


func _attack_target() -> void:
	if attack_timer < attack_cooldown:
		return
	
	attack_timer = 0.0
	
	if animation_tree:
		animation_tree.set("parameters/AttackIdle/request", ONESHOT)
	
	if target:
		var target_vital_manager = target.find_child("VitalsManager", true)
		if target_vital_manager.has_method("take_damage_raw"):
			target_vital_manager.take_damage_raw(attack_damage)


func _on_velocity_computed(safe_velocity: Vector3) -> void:
	velocity = safe_velocity
	move_and_slide()
	_update_animation(velocity.length() > 0.1)


func _on_navigation_finished() -> void:
	_update_animation(false)


func _on_path_changed() -> void:
	pass


func _update_animation(is_moving: bool) -> void:
	if animation_tree:
		animation_tree.set("parameters/Movement/blend_position", Vector2(0.0, 1.0) if is_moving else Vector2(0.0, 0.0))


func take_damage(damage: float, attacker: CharacterBody3D) -> void:
	health -= damage
	
	if attacker != null and is_alive:
		target = attacker
		
	animation_tree.set("parameters/Hit/request", ONESHOT)
	blood_spray.emit()
	_update_health_label(health)
	
	if health <= 0:
		die()


func die() -> void:
	is_alive = false
	
	# Trigger death animation
	animation_tree.set("parameters/Die/request", ONESHOT)
	
	# Show blood pool decal
	blood_pool.show_decal()
	
	# Stop AI, movement, and physics processing
	set_physics_process(false)
	velocity = Vector3.ZERO
	
	# Disable collision so it stops blocking shots and the player can walk through
	for child in get_children():
		if child is CollisionShape3D or child is CollisionPolygon3D:
			child.set_deferred("disabled", true)
	
	# Wait for animation to finish, then free
	await get_tree().create_timer(die_anim_duration).timeout
	queue_free()

func become_hostile(attacker: Node) -> void:
	if not is_alive:
		return

	if attacker == null:
		return

	target = attacker
	nav_agent.target_position = attacker.global_position

	if can_alert_pack:
		alert_pack(attacker)

func alert_pack(attacker: Node) -> void:
	for raptor in get_tree().get_nodes_in_group("Raptors"):

		if raptor == self:
			continue

		if not raptor.is_alive:
			continue

		if raptor.target:
			continue

		var distance := global_position.distance_to(
			raptor.global_position
		)

		if distance <= pack_alert_radius:
			raptor.become_hostile(attacker)

func _update_health_label(new_health: float) -> void:
	health_label.text = str(new_health)


func _on_area_3d_body_entered(body: Node3D) -> void:
	if body.is_in_group("Player"):
		target = body
		nav_agent.target_position = target.global_position
