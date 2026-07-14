class_name AutopilotInput
extends Control


@export var min_value: float = 0.0
@export var max_value: float = 100.0
@export var default_value: float = 0.0
@export var wrap_value: bool = false
@export var input_field: LineEdit
@export var step_sizes: Array[float] = []
@export var step_buttons: Array[Button] = []
@export var show_default_button: bool = false
@export var default_button: Button

var value: float = 0.0
signal on_value_changed(new_value: float)

func _ready():
	init()

func init():
	value = default_value
	assign_step_buttons()
	if show_default_button and default_button:
		default_button.pressed.connect(func(): update_value(default_value))
	
	if input_field:
		input_field.text_submitted.connect(func(text): 
			var parsed = text.to_float()
			update_value(parsed)
		)
	update_display()

func assign_step_buttons():
	for i in range(min(step_sizes.size(), step_buttons.size())):
		var step = step_sizes[i]
		var btn = step_buttons[i]
		btn.pressed.connect(func(): update_value(value + step))

func update_value(new_value: float):
	set_new_value(new_value)
	on_value_changed.emit(value)

func set_new_value(new_value: float):
	if wrap_value:
		var range = max_value - min_value
		if range == 0: return
		var offset = new_value - min_value
		var mod = fmod(offset, range)
		if mod < 0: mod += range
		value = min_value + mod
	else:
		value = clamp(new_value, min_value, max_value)
	update_display()

func set_value(new_value: float):
	set_new_value(new_value)

func update_display():
	if input_field:
		input_field.text = str(value)
