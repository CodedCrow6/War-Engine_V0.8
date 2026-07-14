extends Control
class_name PitchBarElement

@export var labels: Array[Label]

func set_number(num: int):
	if labels != null:
		for label in labels:
			label.text = "- " + str(num)

func update_roll(roll_deg: float):
	# Counter-rotate the text so it stays upright relative to the horizon
	if labels != null:
		for label in labels:
			label.rotation_degrees = roll_deg
