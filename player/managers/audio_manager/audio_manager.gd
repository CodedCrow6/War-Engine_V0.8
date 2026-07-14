extends Node3D

# ══════════════════════════════════════════════════════════════════════════════
# Configuration: References
# ══════════════════════════════════════════════════════════════════════════════
@export_category("References")
@export var parent: CharacterBody3D 
@export var footstep_player: AudioStreamPlayer3D
@export var camera_manager: PlayerCameraManager

# ══════════════════════════════════════════════════════════════════════════════
# Configuration: Character Sounds
# ══════════════════════════════════════════════════════════════════════════════
@export_category("Character Sounds")
@export var jump_sound: AudioStreamPlayer3D
@export var land_sound: AudioStreamPlayer3D
@export var hurt_sound: AudioStreamPlayer3D
@export var pain_loop_sound: AudioStreamPlayer3D 

# ══════════════════════════════════════════════════════════════════════════════
# Configuration: Footsteps
# ══════════════════════════════════════════════════════════════════════════════
@export_category("Footsteps")
@export var footstep_audio: Array[AudioStream] = []
@export var footstep_volume_db: float = -6.0
@export var footstep_audio_bus: String = "PlayerFootsteps"
@export var footstep_random_pitch_semitones: float
@export var footstep_random_volume_offset_db: float

@onready var vitals_manager: VitalsManager 

func _ready() -> void:
	if parent:
		vitals_manager = parent.find_child("VitalsManager", true)
	
	if vitals_manager:
		parent.landed.connect(_on_landed)
		parent.jumped.connect(_on_jumped)
		vitals_manager.health_changed.connect(_on_damage_taken)
		vitals_manager.health_critical.connect(_on_health_critical)
	
	if camera_manager:
		# PlayerController triggers footsteps when the camera bob signals a step
		camera_manager.bob_step.connect(_play_footstep)
		
func _set_up_footstep_audio() -> void:
	var randomizer := AudioStreamRandomizer.new()
	randomizer.random_pitch_semitones    = footstep_random_pitch_semitones
	randomizer.random_volume_offset_db   = footstep_random_volume_offset_db

	var index: int = 0
	for stream in footstep_audio:
		randomizer.add_stream(index, stream)
		index += 1

	footstep_player.stream    = randomizer
	footstep_player.volume_db = footstep_volume_db
	footstep_player.bus       = footstep_audio_bus

func _play_footstep() -> void:
	if footstep_audio.is_empty():
		return
	footstep_player.play()

func _on_landed() -> void:
	if parent.is_alive:
		land_sound.play()

func _on_jumped() -> void:
	if parent.is_alive:
		jump_sound.play()
	
func _on_damage_taken(_value, _max_value) -> void:
	if parent.is_alive:
		hurt_sound.play()

func _on_health_critical() -> void:
	if parent.is_alive:	
		pain_loop_sound.play()
