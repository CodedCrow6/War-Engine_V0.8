## res://player/inventory/weapon_data.gd
## ItemData subclass for all firearms and melee weapons.
class_name WeaponData
extends ItemData

## Restricts which loadout slot this weapon may occupy.
## InventoryManager checks this before allowing an equip.
enum WeaponSlotType { PRIMARY, SECONDARY, MELEE }

@export var weapon_name: StringName
@export var weapon_icon: Texture2D
@export var weapon_weight: float = 1.0
@export var packed_scene: PackedScene

## Slot constraint — set this on each .tres to PRIMARY, SECONDARY, or MELEE.
@export var weapon_slot_type: WeaponSlotType = WeaponSlotType.PRIMARY

func _init() -> void:
	item_type = ItemType.WEAPON
