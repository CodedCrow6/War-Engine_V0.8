## res://ui/inventory/weapon_slot_ui.gd
## WeaponSlotUI
##
## Represents a single loadout slot in the loadout UI. Displays the currently
## equipped WeaponData (if any) and accepts drag-and-drop from WeaponCardUI
## to request an equip via InventoryManager. Never touches WeaponManager directly.
class_name WeaponSlotUI
extends PanelContainer


# ══════════════════════════════════════════════════════════════════════════════
# SIGNALS
# ══════════════════════════════════════════════════════════════════════════════

## Emitted when the player requests to clear this slot (right-click).
signal unequip_requested(slot: WeaponManager.WeaponSlot)


# ══════════════════════════════════════════════════════════════════════════════
# EXPORTS
# ══════════════════════════════════════════════════════════════════════════════

@export_category("Slot Config")
@export var slot: WeaponManager.WeaponSlot

@export_category("References")
## Assigned by InventoryUI at runtime if left empty.
@export var inventory_manager: InventoryManager

@export_category("Nodes")
@export var icon_rect: TextureRect
@export var name_label: Label
@export var empty_label_text: String = "Empty"


# ══════════════════════════════════════════════════════════════════════════════
# STATE
# ══════════════════════════════════════════════════════════════════════════════

var _current_data: WeaponData = null


# ══════════════════════════════════════════════════════════════════════════════
# LIFECYCLE
# ══════════════════════════════════════════════════════════════════════════════

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clear()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT and _current_data != null:
			unequip_requested.emit(slot)


# ══════════════════════════════════════════════════════════════════════════════
# DISPLAY
# ══════════════════════════════════════════════════════════════════════════════

func set_weapon(data: WeaponData) -> void:
	_current_data = data
	if data == null:
		clear()
		return
	if name_label:
		name_label.text = data.display_name
	if icon_rect:
		icon_rect.texture = data.icon if "icon" in data else null
		icon_rect.visible = icon_rect.texture != null


func clear() -> void:
	_current_data = null
	if name_label:
		name_label.text = empty_label_text
	if icon_rect:
		icon_rect.texture = null
		icon_rect.visible = false


# ══════════════════════════════════════════════════════════════════════════════
# DRAG & DROP  —  receiving end (drag source is WeaponCardUI)
# ══════════════════════════════════════════════════════════════════════════════

func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	if not (data is Dictionary) or not data.has("weapon_data"):
		return false
	return data["weapon_data"] != null


func _drop_data(_position: Vector2, data: Variant) -> void:
	if not inventory_manager:
		push_error("[WeaponSlotUI] Cannot equip — inventory_manager not assigned.")
		return
	var weapon_data: WeaponData = data["weapon_data"]
	var ok := inventory_manager.request_equip_weapon(weapon_data, slot)
	if not ok:
		push_warning("[WeaponSlotUI] Equip rejected for slot %s." % WeaponManager.WeaponSlot.keys()[slot])
