## res://player/managers/inventory_manager.gd
## InventoryManager
##
## Owns the player's carried items. Sits under the PlayerController node
## alongside WeaponManager. The UI scene talks only to this manager —
## it never calls WeaponManager directly.
##
## ── Quick wiring guide ─────────────────────────────────────────────────────
##   1. Add InventoryManager as a child of PlayerController.
##   2. Assign the weapon_manager export in the Inspector.
##   3. In your UI scene, get a reference to InventoryManager and:
##        a. Call give_item() to populate the inventory (from pickups etc.)
##        b. Call request_equip_weapon() when the player drags a weapon to a slot.
##        c. Connect inventory_changed / item_equipped signals to refresh the UI.
##   See ## UI API and ## SIGNALS sections for the full contract.
## ──────────────────────────────────────────────────────────────────────────
class_name InventoryManager
extends Node


# ══════════════════════════════════════════════════════════════════════════════
# SIGNALS  —  UI connects to these to stay in sync
# ══════════════════════════════════════════════════════════════════════════════

## Emitted whenever the carried item list changes (add, remove, consume).
## UI should call get_all_items() / get_weapons() etc. to refresh its display.
signal inventory_changed()

## Emitted when a weapon is successfully equipped to a loadout slot.
## slot: WeaponManager.WeaponSlot  |  data: WeaponData
signal item_equipped(slot: int, data: WeaponData)

## Emitted when a weapon slot is cleared.
signal item_unequipped(slot: int)

## Emitted when a MedicalData item is fully consumed (charges == 0).
signal medical_item_depleted(data: MedicalData)

## Emitted when an item is added to the inventory.
signal item_added(data: ItemData)

## Emitted when an item is removed from the inventory entirely.
signal item_removed(data: ItemData)


# ══════════════════════════════════════════════════════════════════════════════
# EXPORTS
# ══════════════════════════════════════════════════════════════════════════════

@export_category("References")
## Must be set in the Inspector — InventoryManager calls equip_weapon() on this.
@export var weapon_manager: WeaponManager

@export_category("Debugging")
@export var debug_enabled: bool = true


# ══════════════════════════════════════════════════════════════════════════════
# INTERNAL STATE
# ══════════════════════════════════════════════════════════════════════════════

## All items the player currently carries.
var _items: Array[ItemData] = []

## Tracks which WeaponData is assigned to each loadout slot (for UI queries).
## Key: WeaponManager.WeaponSlot  |  Value: WeaponData or null
var _equipped_weapons: Dictionary = {}

## Tracks live Weapon node instances spawned per slot so we can free them
## when a weapon is unequipped. Key: slot int  |  Value: Weapon node
var _spawned_weapons: Dictionary = {}


# ══════════════════════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════════════════════

func _ready() -> void:
	if not weapon_manager:
		push_warning("[InventoryManager] weapon_manager is not assigned in the Inspector.")


# ══════════════════════════════════════════════════════════════════════════════
# UI API  —  Your UI scene calls these
# ══════════════════════════════════════════════════════════════════════════════

## Returns a copy of all carried items. Use this to populate inventory grid UI.
func get_all_items() -> Array[ItemData]:
	return _items.duplicate()


## Returns only weapon items. Use to populate the loadout/weapon-select UI.
func get_weapons() -> Array[WeaponData]:
	var result: Array[WeaponData] = []
	for item in _items:
		if item is WeaponData:
			result.append(item)
	return result


## Returns only grenade items.
func get_grenades() -> Array[GrenadeData]:
	var result: Array[GrenadeData] = []
	for item in _items:
		if item is GrenadeData:
			result.append(item)
	return result


## Returns only medical items.
func get_medical_items() -> Array[MedicalData]:
	var result: Array[MedicalData] = []
	for item in _items:
		if item is MedicalData:
			result.append(item)
	return result


## Returns the WeaponData currently equipped in the given slot, or null.
## Use this to show what's loaded in each slot in the loadout UI.
func get_equipped_weapon(slot: WeaponManager.WeaponSlot) -> WeaponData:
	return _equipped_weapons.get(slot, null)


## Returns a snapshot of all equipped slots for UI initialisation.
## Returns Dictionary[WeaponSlot → WeaponData or null]
func get_all_equipped() -> Dictionary:
	return _equipped_weapons.duplicate()


## Called by UI when the player drags a WeaponData card into a loadout slot.
## Returns true if the equip succeeded, false if it was rejected.
func request_equip_weapon(data: WeaponData, slot: WeaponManager.WeaponSlot) -> bool:
	return _equip_weapon_to_slot(data, slot)


## Called by UI when the player drags a weapon out of a slot (clears it).
func request_unequip_weapon(slot: WeaponManager.WeaponSlot) -> void:
	_unequip_slot(slot)


## Called by UI or player input when a medical item is used.
## Delegates to VitalsManager — connect VitalsManager yourself in _ready or Inspector.
## Returns false if the item has no charges left.
func request_use_medical(data: MedicalData) -> bool:
	if not data.has_charges():
		_debug_print("Tried to use %s but it has no charges." % data.display_name)
		return false
	# TODO: trigger use animation on PlayerController / WeaponManager
	# then call _apply_medical(data) after use_time seconds elapses.
	# For now we apply immediately so you can test with VitalsManager.
	_apply_medical(data)
	return true


# ══════════════════════════════════════════════════════════════════════════════
# ITEM MANAGEMENT  —  Call these from pickup/loot logic
# ══════════════════════════════════════════════════════════════════════════════

## Add an item to the inventory. Call this when the player picks something up.
func give_item(data: ItemData) -> void:
	if data == null:
		push_warning("[InventoryManager] give_item() called with null.")
		return
	_items.append(data)
	item_added.emit(data)
	inventory_changed.emit()
	_debug_print("Added: %s" % data.display_name)


## Remove an item from the inventory entirely (dropped, consumed, etc.)
func remove_item(data: ItemData) -> void:
	var idx := _items.find(data)
	if idx == -1:
		push_warning("[InventoryManager] remove_item(): item not in inventory.")
		return
	_items.remove_at(idx)
	item_removed.emit(data)
	inventory_changed.emit()
	_debug_print("Removed: %s" % data.display_name)


## Returns true if the player currently carries the given item.
func has_item(data: ItemData) -> bool:
	return _items.has(data)


## Convenience: find a carried item by its string id.
func find_item_by_id(item_id: StringName) -> ItemData:
	for item in _items:
		if item.id == item_id:
			return item
	return null


# ══════════════════════════════════════════════════════════════════════════════
# WEAPON MANAGER BRIDGE  —  Internal; UI does not call these
# ══════════════════════════════════════════════════════════════════════════════

## Validates the equip request, spawns the weapon scene, and tells WeaponManager.
func _equip_weapon_to_slot(data: WeaponData, slot: WeaponManager.WeaponSlot) -> bool:
	if not weapon_manager:
		push_error("[InventoryManager] Cannot equip — weapon_manager not assigned.")
		return false

	if not has_item(data):
		_debug_print("Equip rejected: %s is not in inventory." % data.display_name)
		return false

	if not _slot_accepts_weapon(data, slot):
		_debug_print("Equip rejected: %s cannot go in slot %s." \
			% [data.display_name, WeaponManager.WeaponSlot.keys()[slot]])
		return false

	# Free any previously spawned weapon in this slot.
	_unequip_slot(slot)

	# Spawn the weapon scene and add it under weapon_manager so it inherits
	# the correct transform hierarchy.
	var instance: Weapon = data.packed_scene.instantiate() as Weapon
	if instance == null:
		push_error("[InventoryManager] packed_scene for %s did not instantiate as Weapon." \
			% data.display_name)
		return false

	weapon_manager.add_child(instance)
	_spawned_weapons[slot] = instance
	_equipped_weapons[slot] = data

	weapon_manager.equip_weapon(instance, slot)
	item_equipped.emit(slot, data)
	_debug_print("Equipped %s → slot %s" % [data.display_name, WeaponManager.WeaponSlot.keys()[slot]])
	return true


## Clears a slot: tells WeaponManager, frees the spawned node, updates tracking.
func _unequip_slot(slot: WeaponManager.WeaponSlot) -> void:
	if not weapon_manager:
		return

	# Free the live node if one exists.
	if _spawned_weapons.has(slot):
		var node: Node = _spawned_weapons[slot]
		if is_instance_valid(node):
			node.queue_free()
		_spawned_weapons.erase(slot)

	if _equipped_weapons.has(slot):
		_equipped_weapons.erase(slot)

	weapon_manager.unequip_weapon(slot)
	item_unequipped.emit(slot)
	_debug_print("Unequipped slot %s" % WeaponManager.WeaponSlot.keys()[slot])


## Returns true if the given slot is the right type for this weapon.
## WeaponData.weapon_slot_type must match the slot category.
func _slot_accepts_weapon(data: WeaponData, slot: WeaponManager.WeaponSlot) -> bool:
	match data.weapon_slot_type:
		WeaponData.WeaponSlotType.PRIMARY:
			return slot == WeaponManager.WeaponSlot.PRIMARY
		WeaponData.WeaponSlotType.SECONDARY:
			return slot == WeaponManager.WeaponSlot.SECONDARY
		WeaponData.WeaponSlotType.MELEE:
			return slot == WeaponManager.WeaponSlot.MELEE
	return false


## Applies heal to VitalsManager, consumes one charge, emits depletion if empty.
## TODO: wire up VitalsManager reference once you're ready to connect them.
func _apply_medical(data: MedicalData) -> void:
	data.consume()
	_debug_print("Used %s — charges remaining: %d" % [data.display_name, data.charges])

	# ── VitalsManager hook ────────────────────────────────────────────────────
	# When you're ready to connect this, either:
	#   a) @export var vitals_manager: VitalsManager  and call it here directly
	#   b) Emit a signal and let VitalsManager connect to it
	# Example direct call (uncomment when ready):
	#   vitals_manager.apply_heal(data.heal_amount, data.use_time)
	# ─────────────────────────────────────────────────────────────────────────

	if not data.has_charges():
		medical_item_depleted.emit(data)
		inventory_changed.emit()


# ══════════════════════════════════════════════════════════════════════════════
# DEBUG
# ══════════════════════════════════════════════════════════════════════════════

func _debug_print(message: String) -> void:
	if debug_enabled:
		print("[%s] : %s" % [name, message])
