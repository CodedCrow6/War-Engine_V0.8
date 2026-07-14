extends Control

class_name PitchLadder

@export var pitch_horizon_prefab: PackedScene
@export var pitch_positive_prefab: PackedScene
@export var pitch_negative_prefab: PackedScene
@export var bar_interval: int = 10
@export var _range: int = 90
@export var camera_node: Camera3D
@export var plane_node: Node3D

var bars: Array[Dictionary] = []

func _ready():
	create_bars()

func set_plane(x) -> void:
	pass

func set_camera(cam):
	pass

func create_bars():
	for i in range(-_range, _range + 1, bar_interval):
		var prefab = null
		if i == 0 or i == 90 or i == -90:
			prefab = pitch_horizon_prefab
		elif i > 0:
			prefab = pitch_positive_prefab
		else:
			prefab = pitch_negative_prefab
			
		if prefab:
			var bar_inst: Control = prefab.instantiate()
			add_child(bar_inst)
			
			if bar_inst.has_method("set_number"):
				bar_inst.set_number(i)
				
			bars.append({
				"control": bar_inst, 
				"angle": float(i), 
				"bar_script": bar_inst
			})

func _process(delta):
	if !plane_node or !camera_node: return
	
	var euler = plane_node.global_transform.basis.get_euler()
	var pitch = -rad_to_deg(euler.x)
	var roll = rad_to_deg(euler.z)
	
	# FIX: Use 'rotation' (radians) instead of 'rect_rotation'
	self.rotation = deg_to_rad(-roll)
	
	var fov = camera_node.fov
	var height = get_viewport().size.y
	
	for data in bars:
		var bar_angle: float = data.angle
		var angle_diff = fmod(bar_angle - pitch + 540, 360) - 180
		
		var pos_y = Utilities.transform_angle(deg_to_rad(angle_diff), deg_to_rad(fov), height)
		
		# Godot Y is down, so we invert
		var final_y = (size.y / 2) - pos_y
		
		if abs(angle_diff) < 90 and final_y > 0 and final_y < size.y:
			data.control.visible = true
			data.control.position.y = final_y
			
			# Counter-rotate the text/bar elements so they stay upright relative to the horizon
			if data.bar_script and data.bar_script.has_method("update_roll"):
				data.bar_script.update_roll(roll)
		else:
			data.control.visible = false

func update_color(color: Color):
	for data in bars:
		if data.control is CanvasItem:
			data.control.modulate = color
