extends TextureProgressBar

class_name FlightBar

enum FillDirection { RIGHT, LEFT, UP, DOWN }

@export var fill_direction: FillDirection = FillDirection.RIGHT

func _set_value(val: float):
	# TextureProgressBar handles direction via 'fill_mode' and 'radial_initial_angle' in Inspector
	# But if you want script control over a custom rect:
	value = val * 100.0 # Assuming 0-1 input to 0-100%
