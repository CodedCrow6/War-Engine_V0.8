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
