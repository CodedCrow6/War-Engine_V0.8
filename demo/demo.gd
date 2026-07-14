extends Control
## Grid Inventory Lite demo. Click "Add item" to fill the grid, then drag
## items between slots to move/swap. Right-click a slot to remove it.

@onready var ui: InventoryUI = $Panel/InventoryUI
@onready var add_button: Button = $Panel/Controls/AddButton
@onready var clear_button: Button = $Panel/Controls/ClearButton
@onready var status: Label = $Panel/Controls/Status

var inventory := Inventory.new(20)
var _items: Array[InvItem] = []


func _ready() -> void:
	_build_item_catalog()
	ui.columns = 5
	ui.set_inventory(inventory)
	inventory.inventory_changed.connect(_update_status)
	inventory.full.connect(func(_item): status.text = "Inventory full!")
	add_button.pressed.connect(_on_add)
	clear_button.pressed.connect(func(): inventory.clear())
	_update_status()


func _build_item_catalog() -> void:
	_items = [
		_make("potion", "Health Potion", Color(0.9, 0.2, 0.3)),
		_make("gold", "Gold Coin", Color(1.0, 0.84, 0.2)),
		_make("sword", "Iron Sword", Color(0.7, 0.7, 0.8)),
		_make("shield", "Wooden Shield", Color(0.55, 0.36, 0.2)),
		_make("gem", "Emerald", Color(0.2, 0.85, 0.5)),
	]


func _make(id: String, item_name: String, color: Color) -> InvItem:
	var item := InvItem.new()
	item.id = id
	item.name = item_name
	item.color = color
	return item


func _on_add() -> void:
	inventory.add_item(_items[randi() % _items.size()])


func _update_status() -> void:
	var used := 0
	for slot in inventory.slots:
		if slot != null:
			used += 1
	status.text = "Slots used: %d / %d   (drag items to move or swap)\n\nLite = move/swap. PRO = stacking, counters & save/load." % [used, inventory.size]
