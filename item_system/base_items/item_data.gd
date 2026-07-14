## res://player/inventory/item_data.gd
## Base resource for every item the player can carry.
## Do not instantiate directly — use WeaponData, GrenadeData, or MedicalData.
class_name ItemData
extends Resource

enum ItemType {
	WEAPON,
	GRENADE,
	MEDICAL,
}

@export var id: StringName        ## Unique key e.g. &"ak74", &"f1_grenade", &"ifak"
@export var display_name: String  ## Shown in inventory UI
@export var icon: Texture2D       ## Slot icon texture
@export var item_type: ItemType   ## Set automatically by each subclass _init()
