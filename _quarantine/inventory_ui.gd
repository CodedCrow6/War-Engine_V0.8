class_name InventoryUserInterfacev
extends Control

@export var inventory_data: InventoryData
@export var slot_scene: PackedScene
@export var slot_scene_small: PackedScene

@onready var slot_group: GridContainer = %SlotGroupSmall
@onready var slot_group_small: GridContainer = %SlotGroupLarge

var current_dragged_item_data: Dictionary = {}

func _ready() -> void:
	update_inventory_data()
	connect_signals()

func _init_inventory_data() -> void:
	for slot in slot_group.get_children():
		slot.queue_free()
	for slot in slot_group_small.get_children():
		slot.queue_free()
	
	if slot_scene_small:
		for item_data in inventory_data.item_data:
			if item_data.slot_size == item_data.SlotSize.SMALL:
				var new_slot:= slot_scene_small.instantiate() as InventorySlot
				new_slot.current_item = item_data
				slot_group_small.add_child(new_slot)
	if slot_scene:
		for item_data in inventory_data.item_data:
			if item_data.slot_size == item_data.SlotSize.LARGE:
					var new_large_slot:= slot_scene.instantiate() as InventorySlot
					new_large_slot.current_item = item_data
					slot_group.add_child(new_large_slot)
				
func connect_signals() -> void:
	GlobalSignals.update_inventory.connect(update_inventory_data)

func update_inventory_data() -> void:
	pass

func _process(_delta: float) -> void:
	if not has_node("ItemDrag"):
		return
	get_node("ItemDrag").position = get_global_mouse_position() - get_node("ItemDrag").size / 2 
