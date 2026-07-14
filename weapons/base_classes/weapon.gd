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
