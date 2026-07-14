@abstract class_name VFXScene
extends Node3D

@export_category("Particle Emitters")
@export var enable_particles: bool = true

@export_category("Decals")
@export var enable_decal: bool = false # Display Decal when emitting
@export var decal_texture: Texture2D
@export var decal_random_offset: Vector2 = Vector2.ZERO
@export var decal_lifetime: float = 0.0 # How long to display decal for.
@export var max_decals: int = 3

@export_category("AudioFX")
@export var enable_sfx: bool = false # Use Sound Fx when emitting
@export var sound_fx_stream: AudioStream # Stream to play with emitting

@export_category("Lights")
@export var enable_light: bool = false # where to enable of disable light in vfx scene.
@export var light_time: float = 0.0 ## How long to keep the light visible

@onready var emitters: Array[GPUParticles3D] = []
@onready var decals: Array[Decal]
@onready var light: OmniLight3D
@onready var sfx_player: AudioStreamPlayer3D

@export var light_timer: Timer
@export var decal_timer: Timer

# Runtime Vars
var source_decal: Decal

func _enter_tree() -> void:
	# Get all child nodes
	var child_nodes: Array[Node] = get_children()
	# GPUParticle emitters
	if enable_particles:
		_get_emitters(child_nodes)
	# Decals
	if enable_decal:
		_get_decal(child_nodes)
	# SoundFX
	if enable_sfx:
		_get_sfx(child_nodes)
	# Light
	if enable_light:
		_get_light(child_nodes)


# =============================================================================#
# Emission Methods
# =============================================================================#

func emit() -> void:
	for e in emitters:
		e.restart()
		if decals.size() > max_decals:
			emit_decal()
			decal_timer.start(decal_lifetime)
		else:
			clear_last_decal()
		
	if enable_light:
		light.visible = true
		light_timer.start(light_time)
	
	if enable_sfx:
		sfx_player.play()

func clear_last_decal() -> void:
	if decals.size() > 0:
		decals.remove_at(0)

func clear_all_decals() -> void:
	decals.clear()
	
func emit_decal() -> void:
	var decal = source_decal.duplicate()
	add_child(decal)
	decal.position.x += _return_random(-decal_random_offset.x, decal_random_offset.x)
	decal.position.z += _return_random(-decal_random_offset.y, decal_random_offset.y)
	decals.append(decal)

func _play_sfx() -> void:
	pass
# =============================================================================#
# Setup methods
# =============================================================================#

func _get_emitters(nodes: Array[Node]) -> void:
	for child in nodes:
		if child is GPUParticles3D:
			emitters.append(child)

func _get_decal(nodes: Array[Node]) -> void:
	for node in nodes:
		if node is Decal:
			source_decal = Decal.new()
			source_decal.texture_albedo = decal_texture
			source_decal.position = Vector3(1.522, -1.062, 0.0)

func _get_sfx(nodes: Array[Node]) -> void:
	for child in nodes:
		if child is AudioStreamPlayer3D:
			sfx_player = child

func _get_light(nodes: Array[Node]) -> void:
	for child in nodes:
		if child is OmniLight3D:
			light = child
	light.visible = false
	light_timer.wait_time = light_time

func _return_random(range_start: float, range_end: float) -> float:
	var ran = randf_range(range_start, range_end)
	return ran

func _get_num_emitters() -> int:
	return emitters.size()

func _get_active_decals() -> int:
	return decals.size()
