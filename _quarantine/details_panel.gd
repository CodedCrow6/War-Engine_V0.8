class_name DetailsPanel
extends PanelContainer

@export var label: Label
@export var data_file_path: String
@export var inventory_ui: InventoryUI

@onready var details_database: Dictionary = {}

@onready var name_value: Label = $MarginContainer/VBoxContainer/Name/PanelContainer2/MarginContainer/NameValue
@onready var origin_value: Label = $MarginContainer/VBoxContainer/Origin/PanelContainer2/MarginContainer/OriginValue
@onready var type_value: Label = $MarginContainer/VBoxContainer/Type/PanelContainer2/MarginContainer/TypeValue
@onready var description_value: Label = $MarginContainer/VBoxContainer/Description/PanelContainer2/MarginContainer/DescriptionValue

@onready var name_label: Label = $MarginContainer/VBoxContainer/Name/PanelContainer/MarginContainer/NameLabel
@onready var origin_label: Label = $MarginContainer/VBoxContainer/Origin/PanelContainer/MarginContainer/OriginLabel
@onready var type_label: Label = $MarginContainer/VBoxContainer/Type/PanelContainer/MarginContainer/TypeLabel
@onready var description_label: Label = $MarginContainer/VBoxContainer/Description/PanelContainer/MarginContainer/DescriptionLabel

var file
var json_text
var json

func _ready() -> void:
	if inventory_ui:
		for child in inventory_ui.slot_group.get_children():
			if child is InventorySlot:
				child.hovering.connect(_on_hover)
				child.hover_canceled.connect(_on_hover_canceled)
	if data_file_path:
		file = FileAccess.open(data_file_path, FileAccess.READ)
	
	if file == null:
		push_error("Cannot open data.json")
		return
func _get_json_text() -> void:
	json_text = file.get_as_text()
	file.close()

func _read_json() -> void:
	json = JSON.new()
	if json.parse(json_text) != OK:
		push_error("Json parsing failed")
		return
	details_database = json.data

func _get_data(item_name: String) -> Dictionary:
	var dict: Dictionary = {}
	if details_database.has(item_name):
		return details_database[item_name]
	else:
		return {}
	
func _on_hover(slot_index: int, item: ItemData) -> void:
	var _item_data = _get_data(item.item_name)
	if _item_data:
		print(_item_data)

func _on_hover_canceled() -> void:
	# Reset values
	name_value.text = ""
	origin_value.text = ""
	type_value.text = ""
	description_value.text = ""
	
	# Set labels visible to false
	name_label.visible = false
	origin_label.visible = false
	type_label.visible = false
	description_label.visible = false
	
