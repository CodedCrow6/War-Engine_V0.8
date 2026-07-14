class_name PlayerHUD
extends Control

# Damage Overlay Texture Rect
@onready var damage_overlay_texture_rect: TextureRect = %DamageOverlayTextureRect

# Weapon Info Panel
@onready var weapon_name_label: Label = $WeaponInfoPanel/VBoxContainer/MarginContainer/PanelContainer/MarginContainer/VBoxContainer/HBoxContainer/WeaponNameLabel
@onready var ammo_loaded_label: Label = $WeaponInfoPanel/VBoxContainer/MarginContainer/PanelContainer/MarginContainer/VBoxContainer/HBoxContainer2/AmmoLoadedtLabel
@onready var slash_label: Label = $WeaponInfoPanel/VBoxContainer/MarginContainer/PanelContainer/MarginContainer/VBoxContainer/HBoxContainer2/SlashLabel
@onready var ammo_reserve_label: Label = $WeaponInfoPanel/VBoxContainer/MarginContainer/PanelContainer/MarginContainer/VBoxContainer/HBoxContainer2/AmmoReserveLabel
@onready var fire_mode_label: Label = $WeaponInfoPanel/VBoxContainer/MarginContainer/PanelContainer/MarginContainer/VBoxContainer/HBoxContainer2/FireModeLabel

# Progress Bars
@onready var health_progress_bar: ProgressBar = %HealthProgressBar
@onready var stamina_progress_bar: ProgressBar = %StaminaProgressBar

@export_category("Configuration")
# Node References
@export var parent: CharacterBody3D
@export var vitals_manager: VitalsManager
@export var weapon_manager: WeaponManager

@export_category("Damage Overlay")
@export var damage_overlay_texture: Texture2D
@export var damage_overlay_length: float = 0.2

var damage_overlay_timer: float = 0.0
var health_critical: bool = false
var is_dead: bool = false
var current_weapon: Weapon

func _ready() -> void:
	# Connect Signals
	if parent:
		if vitals_manager:
			vitals_manager.health_changed.connect(_on_damage_taken)
			vitals_manager.health_critical.connect(_on_health_critical)
			vitals_manager.stamina_changed.connect(_on_stamina_changed)
			vitals_manager.died.connect(_on_death)
			
	if weapon_manager:
		weapon_manager.weapon_changed.connect(_on_weapon_changed)
		weapon_manager.current_weapon.ammo_changed.connect(_on_ammo_changed)
	
	# Force Weapon Info Panel to update
	_update_weapon_info()

func _process(delta: float) -> void:
	if damage_overlay_timer != 0.0:
		damage_overlay_timer -= delta

	if !health_critical:
		if damage_overlay_timer == 0.0:
			if damage_overlay_texture_rect.self_modulate != Color(0.0,0.0,0.0,0.0):
				damage_overlay_texture_rect.self_modulate = Color(0.0,0.0,0.0,0.0)

func _update_healthbar(new_value: float) -> void:
	health_progress_bar.value = new_value

func _on_stamina_changed(new_value: float, _max_value: float) -> void:
	stamina_progress_bar.value = new_value

func _on_damage_taken(new_value: float, _max_value: float) -> void:
	_update_healthbar(new_value)
	damage_overlay_texture_rect.self_modulate.a = 1.0
	damage_overlay_timer = 0.2

func _on_health_critical() -> void:
	health_critical = true
	damage_overlay_texture_rect.self_modulate = Color(1.0,1.0,1.0,1.0)

func _on_death() -> void:
	is_dead = true

func _on_weapon_changed(_slot: int, weapon: Weapon) -> void:
	current_weapon = weapon
	current_weapon.ammo_changed.connect(_on_ammo_changed)
	current_weapon.fire_mode_changed.connect(_on_fire_mode_changed)
	_update_weapon_info()

func _on_ammo_changed(new_value: int, _max_value: int) -> void:
	ammo_loaded_label.text = str(new_value)

func _on_fire_mode_changed(mode) -> void:
	if mode == current_weapon.FireMode.SEMI_AUTO:
		fire_mode_label.text = "|"
	elif mode == current_weapon.FireMode.AUTO:
		fire_mode_label.text = "||||"
		
func _update_weapon_info() -> void:
	if current_weapon:
		weapon_name_label.text = str(current_weapon.weapon_name)
		ammo_loaded_label.text = str(current_weapon.current_ammo)
		ammo_reserve_label.text = str(current_weapon.max_ammo * 5)
	
	
