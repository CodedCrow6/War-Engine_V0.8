extends CanvasLayer

@onready var list_container: VBoxContainer = %VBoxContainer
@onready var scroll : ScrollContainer = %ScrollContainer

var tracked_vars: Dictionary = {}  # name -> Callable
var ui_rows: Dictionary = {}        # name -> HBoxContainer

var _is_visible: bool = false
func _ready() -> void:
	if is_visible:
		show()
	else:
		hide()

func _input(_event: InputEvent) -> void:
	if Input.is_action_just_pressed("toggle_debug_panel"):
		toggle_visible()

# --------------------------------------------------
# REGISTER VARIABLE
# --------------------------------------------------
func register_var(var_name: String, getter: Callable) -> void:
	if tracked_vars.has(var_name):
		return

	tracked_vars[var_name] = getter

	var row := HBoxContainer.new()

	var name_label := Label.new()
	name_label.text = var_name + ": "

	var value_label := Label.new()
	value_label.text = "..."

	row.add_child(name_label)
	row.add_child(value_label)

	list_container.add_child(row)

	ui_rows[var_name] = value_label


# --------------------------------------------------
# UNREGISTER VARIABLE
# --------------------------------------------------
func unregister_var(var_name: String) -> void:
	if tracked_vars.has(var_name):
		tracked_vars.erase(var_name)

	if ui_rows.has(var_name):
		ui_rows[var_name].get_parent().queue_free()
		ui_rows.erase(var_name)


# --------------------------------------------------
# UPDATE UI
# --------------------------------------------------
func _process(_delta: float) -> void:
	for var_name in tracked_vars.keys():
		var getter: Callable = tracked_vars[var_name]

		var value = getter.call()

		ui_rows[var_name].text = str(value)

func toggle_visible() -> void:
	if _is_visible == true:
		show()
	elif _is_visible == false:
		hide()
