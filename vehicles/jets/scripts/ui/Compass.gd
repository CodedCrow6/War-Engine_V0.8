extends Control

class_name Compass

@export var tick_large_prefab: PackedScene
@export var tick_small_prefab: PackedScene
@export var text_prefab: PackedScene
@export var large_tick_interval: int = 45
@export var small_tick_interval: int = 15
@export var camera_node: Camera3D
@export var plane_node: Node3D

const DIRECTIONS = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

var ticks: Array[Control] = []
var tick_texts: Array[Label] = []

func _ready():
	create_ticks()

func set_plane(x) -> void:
	pass

func set_camera(cam):
	pass
	
func create_ticks():
	for i in range(0, 360, small_tick_interval):
		var is_large = (i % large_tick_interval == 0)
		var prefab = tick_large_prefab if is_large else tick_small_prefab
		
		if prefab:
			var tick_inst: Control = prefab.instantiate()
			add_child(tick_inst)
			ticks.append(tick_inst)
			
			if is_large:
				var text_inst: Label = text_prefab.instantiate() if text_prefab else Label.new()
				# Handle cardinal directions
				var dir_index = int(i / 45) % 8
				text_inst.text = DIRECTIONS[dir_index] if (i % 45 == 0) else str(i)
				
				tick_inst.add_child(text_inst)
				tick_texts.append(text_inst)
				
			# Initial position (centered horizontally)
			tick_inst.position.x = size.x / 2

func _process(delta):
	if !plane_node or !camera_node: return
	
	var yaw = plane_node.global_transform.basis.get_euler().y
	var deg_yaw = rad_to_deg(yaw)
	
	var fov = camera_node.fov
	var height = get_viewport().size.y
	
	for i in range(ticks.size()):
		var tick = ticks[i]
		var angle = i # The angle this tick represents (0-360)
		
		# Calculate difference between plane heading and tick angle (-180 to 180)
		var diff = fmod(angle - deg_yaw + 540, 360) - 180
		
		# Convert angle to pixel offset from center using Utilities singleton
		var pos_x = Utilities.transform_angle(deg_to_rad(diff), deg_to_rad(fov), height)
		
		# Offset from center of the control node
		var final_x = (size.x / 2) + pos_x
		
		# Only show if within view frustum roughly
		if abs(diff) < 90:
			tick.visible = true
			tick.position.x = final_x
		else:
			tick.visible = false

func update_color(color: Color):
	for tick in ticks:
		if tick is CanvasItem:
			tick.modulate = color
			
	for text in tick_texts:
		if text is CanvasItem:
			text.modulate = color
