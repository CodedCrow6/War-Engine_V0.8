## res://ui/inventory/inventory_ui.gd
## InventoryUI
##
## Top-level loadout screen. Talks only to InventoryManager (never
## WeaponManager directly). Renders the carried-weapon list and loadout
## slots, and stays in sync via InventoryManager's signals.
##
## ── Suggested scene tree ───────────────────────────────────────────────────
##   InventoryUI (Control)                 ← this script
##    ├─ LoadoutRow (HBoxContainer)
##    │   ├─ PrimarySlot   (WeaponSlotUI, slot = PRIMARY)
##    │   ├─ SecondarySlot (WeaponSlotUI, slot = SECONDARY)
##    │   └─ MeleeSlot     (WeaponSlotUI, slot = MELEE)
##    └─ InventoryGrid (GridContainer)      ← weapon_card_scene instances go here
## ──────────────────────────────────────────────────────────────────────────
class_name InventoryUI
extends Control


# ══════════════════════════════════════════════════════════════════════════════
# EXPORTS
# ══════════════════════════════════════════════════════════════════════════════

@export_category("References")
@export var inventory_manager: InventoryManager

@export_category("Nodes")
@export var slot_widgets: Array[WeaponSlotUI] = []
@export var inventory_grid: Container

@export_category("Card Scene")
## A .tscn whose root script is WeaponCardUI.
@export var weapon_card_scene: PackedScene


# ══════════════════════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════════════════════

func _ready() -> void:
	if not inventory_manager:
		push_warning("[InventoryUI] inventory_manager is not assigned in the Inspector.")
		return

	for slot_widget in slot_widgets:
		slot_widget.inventory_manager = inventory_manager
		if not slot_widget.unequip_requested.is_connected(_on_unequip_requested):
			slot_widget.unequip_requested.connect(_on_unequip_requested)

	inventory_manager.inventory_changed.connect(_refresh_inventory_grid)
	inventory_manager.item_equipped.connect(_on_item_equipped)
	inventory_manager.item_unequipped.connect(_on_item_unequipped)

	_refresh_inventory_grid()
	_refresh_all_slots()


# ══════════════════════════════════════════════════════════════════════════════
# SIGNAL HANDLERS
# ══════════════════════════════════════════════════════════════════════════════

func _on_item_equipped(slot: int, data: WeaponData) -> void:
	var widget := _find_slot_widget(slot)
	if widget:
		widget.set_weapon(data)
	_refresh_inventory_grid()


func _on_item_unequipped(slot: int) -> void:
	var widget := _find_slot_widget(slot)
	if widget:
		widget.clear()
	_refresh_inventory_grid()


func _on_unequip_requested(slot: WeaponManager.WeaponSlot) -> void:
	inventory_manager.request_unequip_weapon(slot)


# ══════════════════════════════════════════════════════════════════════════════
# REFRESH
# ══════════════════════════════════════════════════════════════════════════════

func _refresh_all_slots() -> void:
	var equipped: Dictionary = inventory_manager.get_all_equipped()
	for slot_widget in slot_widgets:
		slot_widget.set_weapon(equipped.get(slot_widget.slot, null))


func _refresh_inventory_grid() -> void:
	if not inventory_grid or not weapon_card_scene:
		return

	for child in inventory_grid.get_children():
		child.queue_free()

	var equipped_data: Array = inventory_manager.get_all_equipped().values()

	for weapon_data in inventory_manager.get_weapons():
		# Skip weapons already sitting in a slot so they don't show twice.
		if weapon_data in equipped_data:
			continue
		var card: WeaponCardUI = weapon_card_scene.instantiate() as WeaponCardUI
		if card == null:
			push_error("[InventoryUI] weapon_card_scene root is not a WeaponCardUI.")
			continue
		card.weapon_data = weapon_data
		inventory_grid.add_child(card)


func _find_slot_widget(slot: int) -> WeaponSlotUI:
	for widget in slot_widgets:
		if widget.slot == slot:
			return widget
	return null
