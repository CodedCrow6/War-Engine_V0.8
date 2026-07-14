## res://ui/inventory/weapon_card_ui.gd
## WeaponCardUI
##
## Represents one carried weapon in the inventory list. Draggable onto a
## WeaponSlotUI to request an equip. Display + drag-source only — it never
## calls InventoryManager directly; WeaponSlotUI._drop_data() does that.
class_name WeaponCardUI
extends PanelContainer


@export_category("Nodes")
@export var icon_rect: TextureRect
@export var name_label: Label

var weapon_data: WeaponData:
	set(value):
		weapon_data = value
		_refresh_display()


func _refresh_display() -> void:
	if weapon_data == null:
		return
	if name_label:
		name_label.text = weapon_data.display_name
	if icon_rect:
		icon_rect.texture = weapon_data.icon if "icon" in weapon_data else null
		icon_rect.visible = icon_rect.texture != null


func _get_drag_data(_position: Vector2) -> Variant:
	if weapon_data == null:
		return null

	var preview := PanelContainer.new()
	var preview_label := Label.new()
	preview_label.text = weapon_data.display_name
	preview.add_child(preview_label)
	set_drag_preview(preview)

	return {"weapon_data": weapon_data}
