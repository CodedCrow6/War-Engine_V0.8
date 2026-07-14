class_name PlaneAudioManager
extends Node3D

# ============================================================================
# AUDIO NODE REFERENCES
# Ensure these child nodes exist in your scene tree under this manager
# ============================================================================

@onready var engine_sound_player: AudioStreamPlayer3D = $EngineSoundPlayer
@onready var start_sound_player: AudioStreamPlayer3D = $StartSoundPlayer
@onready var landing_gear_hydraulic_sound_player: AudioStreamPlayer3D = $LandingGearHydraulicSoundPlayer
@onready var missile_fire_sound_player: AudioStreamPlayer3D = $MissileFireSoundPlayer
@onready var cannon_fire_sound_player: AudioStreamPlayer3D = $CannonFireSoundPlayer
@onready var incoming_missile_sound_player: AudioStreamPlayer3D = $IncomingSoundPlayer
@onready var altitude_warning_sound_player: AudioStreamPlayer3D = $AltitudeWarningSoundPlayer
@onready var crash_sound_player: AudioStreamPlayer3D = $CrashSoundPlayer

# ============================================================================
# CONFIGURATION PARAMETERS
# ============================================================================

## Reference to the PlaneController for reading flight state
@export var plane_controller: PlaneController

# ============================================================================
# INTERNAL STATE
# ============================================================================

var _last_incoming_missile: Missile = null
var _altitude_warning_active: bool = false

func _ready() -> void:
	# Guard against missing audio nodes to prevent runtime errors
	if !engine_sound_player:
		push_error("PlaneAudioManager: 'EngineSoundPlayer' node not found!")
	if !crash_sound_player:
		push_warning("PlaneAudioManager: 'CrashSoundPlayer' node not found. Crash audio will be silent.")
		
	# Ensure engine sound loops if it isn't set to loop in the resource itself
	if engine_sound_player.stream:
		engine_sound_player.stream.loop = true

func _process(delta: float) -> void:
	if !plane_controller: return
	
	_update_engine_audio(delta)
	_check_altitude_warning()
	_check_incoming_missile()

# ============================================================================
# ENGINE AUDIO SYSTEM
# Strict state-based switching: Spool -> Start Sound, Running -> Engine Loop
# ============================================================================

func _update_engine_audio(delta: float) -> void:
	if !engine_sound_player or !start_sound_player: return
	
	if plane_controller.is_spooling:
		# STATE: SPOOLING
		# Play the starter motor sound. Do NOT play the main engine loop yet.
		if !start_sound_player.playing:
			start_sound_player.play()
		
		# Ensure main engine is stopped during spool
		if engine_sound_player.playing:
			engine_sound_player.stop()
			
	elif plane_controller.engine_on:
		# STATE: ENGINE RUNNING (SPOOLED)
		# Stop the starter sound immediately if it's still playing
		if start_sound_player.playing:
			start_sound_player.stop()
		
		# Play the main engine loop
		if !engine_sound_player.playing:
			engine_sound_player.play()
			
	else:
		# STATE: ENGINE OFF
		# Stop everything
		if start_sound_player.playing:
			start_sound_player.stop()
			
		if engine_sound_player.playing:
			engine_sound_player.stop()

# ============================================================================
# EVENT-DRIVEN SOUND EFFECTS
# ============================================================================

## Plays a one-shot sound effect. Restarts if already playing.
func play_sound(sound_player: AudioStreamPlayer3D) -> void:
	if sound_player:
		sound_player.stop()
		sound_player.play()

## Call this from PlaneController.toggle_flaps() or when gear state changes
func play_landing_gear_sound() -> void:
	play_sound(landing_gear_hydraulic_sound_player)

## Call this from PlaneController.try_fire_missile()
func play_missile_fire_sound() -> void:
	play_sound(missile_fire_sound_player)

## Call this from PlaneController.update_cannon() when firing
func play_cannon_fire_sound() -> void:
	if cannon_fire_sound_player and !cannon_fire_sound_player.playing:
		cannon_fire_sound_player.play()

## Call this from PlaneController._on_body_entered() on crash
func play_crash_sound() -> void:
	play_sound(crash_sound_player)

# ============================================================================
# AUTOMATIC WARNING SYSTEMS
# ============================================================================

func _check_altitude_warning() -> void:
	if !plane_controller or !altitude_warning_sound_player: return
	
	# Trigger warning below 200ft AGL when descending faster than 500fpm
	var agl_ft: float = plane_controller.radar_alt * Units.meters_to_feet
	var descent_fpm: float = plane_controller.linear_velocity.y * Units.meters_to_feet * 60
	
	var should_warn: bool = (agl_ft < 200.0 and agl_ft > 0.0 and descent_fpm < -500.0)
	
	if should_warn and !_altitude_warning_active:
		_altitude_warning_active = true
		play_sound(altitude_warning_sound_player)
	elif !should_warn:
		_altitude_warning_active = false

func _check_incoming_missile() -> void:
	if !plane_controller or !incoming_missile_sound_player: return
	
	var target_node: Target = plane_controller.get_node_or_null("Target") as Target
	var incoming: Missile = target_node.get_incoming_missile() if target_node else null
	
	if incoming and incoming != _last_incoming_missile:
		_last_incoming_missile = incoming
		play_sound(incoming_missile_sound_player)
	elif !incoming:
		_last_incoming_missile = null
