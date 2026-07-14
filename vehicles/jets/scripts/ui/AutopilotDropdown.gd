class_name AutopilotDropdown
extends OptionButton


signal on_value_changed(value: int)

func _ready():
	item_selected.connect(_on_item_selected)

func _on_item_selected(index: int):
	on_value_changed.emit(index)

func set_value(value: int):
	select(value)

func set_labels(values: Array[String]):
	clear()
	for val in values:
		add_item(val)
	if values.size() > 0:
		select(0)
