## res://player/managers/weapon_manager.gd
## WeaponManager
class_name WeaponManager
extends Node3D

# ══════════════════════════════════════════════════════════════════════════════
# ENUMS
# ══════════════════════════════════════════════════════════════════════════════

enum WeaponSlot {
	PRIMARY    = 0,
	SECONDARY  = 1,
	MELEE      = 2,
	GRENADE_1  = 3,
	GRENADE_2  = 4,
	GRENADE_3  = 5,
}

enum MountState { WEAPON, GRENADE, EMPTY, MELEE}

# ══════════════════════════════════════════════════════════════════════════════
# SIGNALS
# ══════════════════════════════════════════════════════════════════════════════

signal weapon_changed(slot: WeaponSlot, weapon: Weapon)
signal active_slot_changed(slot: WeaponSlot, weapon: Weapon)

# ══════════════════════════════════════════════════════════════════════════════
# EXPORTS
# ══════════════════════════════════════════════════════════════════════════════

@export_category("References")
@export var aim_offset: Node3D
@export var weapon_mount: Node3D
@export var grenade_mount: Node3D
@export var knife_mount: Node3D

@export_category("Spatial")
@export var lean_left_weapon_pos: Vector3 = Vector3(-0.01, 0.005, 0.019)

@export_category("Debugging")
@export var debug_enabled: bool = true

@export_category("Development Only")
@export var dev_scan_children: bool = true

# ══════════════════════════════════════════════════════════════════════════════
# STATE
# ══════════════════════════════════════════════════════════════════════════════

var _slots: Dictionary = {
	WeaponSlot.PRIMARY:   null,
	WeaponSlot.SECONDARY: null,
	WeaponSlot.MELEE:     null,
	WeaponSlot.GRENADE_1: null,
	WeaponSlot.GRENADE_2: null,
	WeaponSlot.GRENADE_3: null,
}

var active_slot: WeaponSlot = WeaponSlot.PRIMARY

var knife_weapon: Weapon = null

var current_weapon: Weapon:
	get:
		if active_slot == WeaponSlot.MELEE:
			return knife_weapon
		return _slots.get(active_slot, null)

var is_leaning_left: bool = false
var is_aiming: bool = false

var _mount_state: MountState = MountState.WEAPON
var _target_weapon_pos: Vector3 = Vector3.ZERO

const CYCLE_SLOTS: Array[WeaponSlot] = [
	WeaponSlot.PRIMARY,
	WeaponSlot.SECONDARY,
	WeaponSlot.MELEE,
]

const GRENADE_SLOTS: Array[WeaponSlot] = [
	WeaponSlot.GRENADE_1,
	WeaponSlot.GRENADE_2,
	WeaponSlot.GRENADE_3,
]

# ══════════════════════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════════════════════

func _ready() -> void:
	if dev_scan_children:
		_scan_child_weapons()

	_init_knife()
	_refresh_mount_visibility()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("equip_slot_1"):
		_set_active_slot(WeaponSlot.PRIMARY)
	elif event.is_action_pressed("equip_slot_2"):
		_set_active_slot(WeaponSlot.SECONDARY)
	elif event.is_action_pressed("equip_slot_3"):
		_set_active_slot(WeaponSlot.MELEE)
	elif event.is_action_pressed("equip_slot_4"):
		_set_active_slot(WeaponSlot.GRENADE_1)
	elif event.is_action_pressed("equip_slot_5"):
		_set_active_slot(WeaponSlot.GRENADE_2)
	elif event.is_action_pressed("equip_slot_6"):
		_set_active_slot(WeaponSlot.GRENADE_3)

	elif event.is_action_pressed("cycle_weapon"):
		_cycle_weapon_slots()

	elif event.is_action_pressed("equip_grenade"):
		_toggle_grenade()

	elif event.is_action_pressed("toggle_fire_mode"):
		if current_weapon:
			current_weapon.toggle_fire_mode()

	elif event.is_action_pressed("reload"):
		reload()

	elif event.is_action_released("fire"):
		if current_weapon:
			current_weapon.release_trigger()

	elif event.is_action_released("check_mag"):
		if current_weapon:
			current_weapon.check_mag()
	
	elif event.is_action_pressed("equip_melee"):
		_set_active_slot(WeaponSlot.MELEE)
	
func _physics_process(delta: float) -> void:
	if not current_weapon:
		return

	if Input.is_action_pressed("aim"):
		is_aiming = true
		_target_weapon_pos = current_weapon.aim_position
	else:
		is_aiming = false
		_target_weapon_pos = current_weapon.base_position

	if is_aiming and is_leaning_left:
		_target_weapon_pos = lean_left_weapon_pos

	current_weapon.position = current_weapon.position.lerp(
		_target_weapon_pos,
		delta * current_weapon.aim_speed
	)

	if Input.is_action_pressed("fire"):
		current_weapon.fire(true)

# ══════════════════════════════════════════════════════════════════════════════
# KNIFE INIT
# ══════════════════════════════════════════════════════════════════════════════

func _init_knife() -> void:
	if not knife_mount:
		return

	for child in knife_mount.get_children():
		if child is Weapon:
			knife_weapon = child
			knife_weapon.visible = false
			knife_weapon.position = knife_weapon.base_position
			break

# ══════════════════════════════════════════════════════════════════════════════
# PUBLIC API
# ══════════════════════════════════════════════════════════════════════════════

func equip_weapon(weapon: Weapon, slot: WeaponSlot) -> void:
	if slot == WeaponSlot.MELEE:
		return

	var previous := _slots.get(slot) as Weapon

	if previous:
		previous.visible = false

	_slots[slot] = weapon

	if weapon:
		weapon.visible = (slot == active_slot)
		weapon.position = weapon.base_position

	weapon_changed.emit(slot, weapon)

	if slot == active_slot:
		_refresh_mount_visibility()

func unequip_weapon(slot: WeaponSlot) -> void:
	equip_weapon(null, slot)

func get_weapon(slot: WeaponSlot) -> Weapon:
	return _slots.get(slot, null)

func has_weapon(slot: WeaponSlot) -> bool:
	return _slots.get(slot, null) != null

func reload() -> void:
	if current_weapon:
		current_weapon.reload()

# ══════════════════════════════════════════════════════════════════════════════
# SLOT SWITCHING
# ══════════════════════════════════════════════════════════════════════════════

func _set_active_slot(slot: WeaponSlot) -> void:
	if slot == active_slot:
		return
	if not has_weapon(slot) and slot != WeaponSlot.MELEE:
		return

	var outgoing := current_weapon
	if outgoing:
		outgoing.visible = false

	active_slot = slot

	var incoming := current_weapon
	if incoming:
		incoming.visible = true
		_target_weapon_pos = incoming.base_position

	if knife_mount:
		if slot == WeaponSlot.MELEE:
			knife_mount.visible = true

	_refresh_mount_visibility()
	active_slot_changed.emit(active_slot, incoming)

func _cycle_weapon_slots() -> void:
	var current_index := CYCLE_SLOTS.find(active_slot)
	if current_index == -1:
		_set_active_slot(WeaponSlot.PRIMARY)
		return

	for i in range(1, CYCLE_SLOTS.size() + 1):
		var candidate := CYCLE_SLOTS[(current_index + i) % CYCLE_SLOTS.size()]
		if has_weapon(candidate):
			_set_active_slot(candidate)
			return

func _toggle_grenade() -> void:
	if _is_grenade_slot(active_slot):
		if has_weapon(WeaponSlot.PRIMARY):
			_set_active_slot(WeaponSlot.PRIMARY)
		elif has_weapon(WeaponSlot.SECONDARY):
			_set_active_slot(WeaponSlot.SECONDARY)
		return

	for slot in GRENADE_SLOTS:
		if has_weapon(slot):
			_set_active_slot(slot)
			return

func _is_grenade_slot(slot: WeaponSlot) -> bool:
	return slot in GRENADE_SLOTS

# ══════════════════════════════════════════════════════════════════════════════
# MOUNT VISIBILITY
# ══════════════════════════════════════════════════════════════════════════════

func _refresh_mount_visibility() -> void:
	var is_grenade := _is_grenade_slot(active_slot)

	if weapon_mount:
		weapon_mount.visible = not is_grenade and active_slot != WeaponSlot.MELEE

	if grenade_mount:
		grenade_mount.visible = is_grenade

	if knife_mount:
		knife_mount.visible = (active_slot == WeaponSlot.MELEE)

	_mount_state = MountState.MELEE if active_slot == WeaponSlot.MELEE else (
		MountState.GRENADE if is_grenade else MountState.WEAPON
	)

# ══════════════════════════════════════════════════════════════════════════════
# DEV SCAN
# ══════════════════════════════════════════════════════════════════════════════

func _scan_child_weapons() -> void:
	if weapon_mount:
		var order := [
			WeaponSlot.PRIMARY,
			WeaponSlot.SECONDARY,
			WeaponSlot.MELEE
		]

		var i := 0
		for child in weapon_mount.get_children():
			if child is Weapon and i < order.size():
				var slot = order[i]
				_slots[slot] = child
				child.visible = false
				i += 1

	if grenade_mount:
		var gi := 0
		for child in grenade_mount.get_children():
			if child is Weapon and gi < GRENADE_SLOTS.size():
				_slots[GRENADE_SLOTS[gi]] = child
				child.visible = false
				gi += 1

	if current_weapon:
		current_weapon.visible = true

	_refresh_mount_visibility()

# ══════════════════════════════════════════════════════════════════════════════
# DEBUG
# ══════════════════════════════════════════════════════════════════════════════

func _debug_print(msg: String) -> void:
	if debug_enabled:
		print("[%s] %s" % [name, msg])
