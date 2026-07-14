class_name SpatialAudioPlayer3D
extends AudioStreamPlayer3D

@export var max_raycast_distance: float = 30.0 # How far will the raycasts cast in meters
@export var update_frequency_seconds: float = 0.5 # How often will the spatial audio update
@export var max_reverb_wetness: float = 0.5 # The max amount of reverb wetness applied
@export var wall_lowpass_cutoff_amount: int = 600 # The max amount of low pass , when i player is directly behind a wall 

@onready var ray_cast_down: RayCast3D = %RayCastDown
@onready var ray_cast_left: RayCast3D = %RayCastLeft
@onready var ray_cast_right: RayCast3D = %RayCastRight
@onready var ray_cast_forward: RayCast3D = %RayCastForward
@onready var ray_cast_forward_left: RayCast3D = %RayCastForwardLeft
@onready var ray_cast_forward_right: RayCast3D = %RayCastForwardRight
@onready var ray_cast_backward: RayCast3D = %RayCastBackward
@onready var ray_cast_backward_right: RayCast3D = %RayCastBackwardRight
@onready var ray_cast_backward_left: RayCast3D = %RayCastBackwardLeft
@onready var ray_cast_up: RayCast3D = %RayCastUp
@onready var ray_cast_player: RayCast3D = %RayCastPlayer


var _raycast_array: Array = [] # Array of raycasts
var _distance_array: Array = [0,0,0,0,0,0,0,0,0,0] # This will lazily update distance array
var _last_update_time: float = 0.0 # Time since last update
var _update_distances: bool = true # Toggle distance updates
var _current_raycast_index: int = 0 # The current raycast to be updated 

# Audio bus to assign this audio to
var _audio_bus_index = null
var _audio_bus_name: String = ""

# Effects 
var _reverb_effect: AudioEffectReverb
var _lowpass_filter: AudioEffectLowPassFilter

# Target parameters
var _target_lowpass_cutoff: float = 2000.0
var _target_reverb_room_size: float = 0.0
var _target_reverb_wetness: float = 0.0
var _target_volume_db: float = 0.0


func _ready() -> void:
	
	# Create audio bus through which to route effects
	_audio_bus_index = AudioServer.bus_count
	_audio_bus_name = "SpatialBus"+str(_audio_bus_index)
	
	AudioServer.add_bus(_audio_bus_index)
	AudioServer.set_bus_name(_audio_bus_index, _audio_bus_name)
	AudioServer.set_bus_send(_audio_bus_index, bus)
	self.bus = _audio_bus_name
	
	# Add Effects to the bus
	AudioServer.add_bus_effect(_audio_bus_index, AudioEffectReverb.new(), 0)
	_reverb_effect = AudioServer.get_bus_effect(_audio_bus_index, 0)
	AudioServer.add_bus_effect(_audio_bus_index, AudioEffectLowPassFilter.new(), 1)
	_lowpass_filter = AudioServer.get_bus_effect(_audio_bus_index, 1)
	
	# Capture the target volume, lerp from no sound to where it should be 
	_target_volume_db = volume_db
	volume_db = -60.0
	
	_init_raycasts()

func _init_raycasts() -> void:
	
	ray_cast_down.target_position = Vector3(0,-max_raycast_distance,0)
	ray_cast_left.target_position = Vector3(max_raycast_distance,0,0)
	ray_cast_right.target_position = Vector3(-max_raycast_distance,0,0)
	ray_cast_forward.target_position = Vector3(0,0,max_raycast_distance)
	ray_cast_forward_left.target_position = Vector3(0,0,max_raycast_distance)
	ray_cast_forward_right.target_position = Vector3(0,0,max_raycast_distance)
	ray_cast_backward_right.target_position = Vector3(0,0,-max_raycast_distance)
	ray_cast_backward_left.target_position = Vector3(0,0,-max_raycast_distance)
	ray_cast_backward.target_position = Vector3(0,0,-max_raycast_distance)
	ray_cast_up.target_position = Vector3(0,max_raycast_distance,0)
	
	ray_cast_player.target_position = Vector3(0,0,max_raycast_distance)
	
	# Add raycasts to raycast array
	_raycast_array.append(ray_cast_down)
	_raycast_array.append(ray_cast_left)
	_raycast_array.append(ray_cast_right)
	_raycast_array.append(ray_cast_forward)
	_raycast_array.append(ray_cast_forward_left)
	_raycast_array.append(ray_cast_forward_right)
	_raycast_array.append(ray_cast_backward_right)
	_raycast_array.append(ray_cast_backward_left)
	_raycast_array.append(ray_cast_backward)
	_raycast_array.append(ray_cast_up)

func _on_update_raycast_distance(raycast: RayCast3D, raycast_index: int) -> void:
	
	raycast.force_raycast_update()
	var collider = raycast.get_collider()
	if collider != null:
		_distance_array[raycast_index] = self.global_position.distance_to(raycast.get_collision_point())
	else:
		_distance_array[raycast_index] = -1	
	raycast.enabled = false # Prevent raycast from running non stop 
	
func _on_update_spatial_audio(player: Node3D) -> void:
		pass
	
func _on_update_reverb(_player: Node3D) -> void:
	pass

func _on_update_lowpass_filter(_player: Node3D) -> void:
	pass
	
