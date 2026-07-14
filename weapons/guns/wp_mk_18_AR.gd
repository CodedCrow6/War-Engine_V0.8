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
