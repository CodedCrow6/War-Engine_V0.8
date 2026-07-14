## res://player/inventory/grenade_data.gd
## ItemData subclass for throwable explosives.
class_name GrenadeData
extends ItemData

## The grenade's .tscn (your GLB-backed scene).
@export var packed_scene: PackedScene

## Stack size — how many of this grenade type the player carries.
@export var count: int = 1

func _init() -> void:
	item_type = ItemType.GRENADE
