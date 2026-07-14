extends Node3D

class_name PlaneWeaponController

# ============================================================================
# WEAPONS SYSTEM EXPORTS
# ============================================================================
@export var hardpoints: Array[Marker3D] = []
@export var missile_reload_time: float = 5.0
@export var missile_debounce_time: float = 0.5
@export var missile_prefab: PackedScene
@export var target: Target = Target.new()
@export var lock_range: float = 5000.0
@export var lock_speed: float = 10.0
@export var lock_angle: float = 30.0
@export var cannon_fire_rate: float = 600.0
@export var cannon_debounce_time: float = 0.1
@export var cannon_spread: float = 0.05
@export var cannon_spawn_point: Marker3D
@export var bullet_prefab: PackedScene

# ============================================================================
# INTERNAL STATE VARIABLES
# ============================================================================
var missile_index: int = 0
var missile_reload_timers: Array[float] = []
var missile_debounce_timer: float = 0.0
var missile_lock_direction: Vector3 = Vector3.FORWARD
var cannon_firing: bool = false
var cannon_debounce_timer: float = 0.0
var cannon_firing_timer: float = 0.0
var missile_locked: bool = false
var missile_tracking: bool = false

# Reference to the parent plane for physics/transform data
@export var _plane: PlaneController

func _ready():
	
	if !_plane:
		push_error("PlaneWeaponController must be a child of PlaneController")
		return
		
	for i in range(hardpoints.size()):
		missile_reload_timers.append(0.0)

# ============================================================================
# INPUT INTERFACE
# ============================================================================
func set_cannon_input(input: bool):
	if _plane.dead: return
	cannon_firing = input

func try_fire_missile():
	if _plane.dead: return
	for i in range(hardpoints.size()):
		var index: int = (missile_index + i) % hardpoints.size()
		if missile_debounce_timer == 0 and missile_reload_timers[index] == 0:
			fire_missile(index)
			missile_index = (index + 1) % hardpoints.size()
			missile_reload_timers[index] = missile_reload_time
			missile_debounce_timer = missile_debounce_time
			if _plane.animation: 
				_plane.animation.show_missile_graphic(index, false)
			break

func fire_missile(index: int):
	var hardpoint: Marker3D = hardpoints[index]
	var missile_go: Node3D = missile_prefab.instantiate()
	get_tree().root.add_child(missile_go)
	missile_go.global_transform = hardpoint.global_transform
	var missile: Missile = missile_go as Missile
	if missile:
		missile.launch(_plane, target if missile_locked else null)

func fire_cannon() -> void:
	pass
	
# ============================================================================
# MAIN UPDATE LOOP
# ============================================================================
func update_weapons(delta: float):
	update_weapon_cooldown(delta)
	update_missile_lock(delta)
	update_cannon(delta)

func update_weapon_cooldown(delta: float):
	missile_debounce_timer = max(0, missile_debounce_timer - delta)
	cannon_debounce_timer = max(0, cannon_debounce_timer - delta)
	cannon_firing_timer = max(0, cannon_firing_timer - delta)
	
	for i in range(missile_reload_timers.size()):
		missile_reload_timers[i] = max(0, missile_reload_timers[i] - delta)
		if missile_reload_timers[i] == 0 and _plane.animation:
			_plane.animation.show_missile_graphic(i, true)

func update_missile_lock(delta: float):
	var target_dir: Vector3 = Vector3.FORWARD
	missile_tracking = false
	
	if target:
		var error: Vector3 = target.position - _plane.global_transform.origin
		var error_dir: Vector3 = _plane.transform.basis.inverse() * error.normalized()
		
		if error.length() <= lock_range and Vector3.FORWARD.angle_to(error_dir) <= deg_to_rad(lock_angle):
			missile_tracking = true
			target_dir = error_dir
			
	missile_lock_direction = missile_lock_direction.slerp(target_dir, deg_to_rad(lock_speed) * delta).normalized()
	missile_locked = target != null and missile_tracking and missile_lock_direction.angle_to(target_dir) < deg_to_rad(lock_speed) * delta

func update_cannon(_delta: float):
	if cannon_firing and cannon_firing_timer == 0:
		cannon_firing_timer = 60.0 / cannon_fire_rate
		# TODO: Instantiate bullet prefab at cannon_spawn_point with spread
		pass
