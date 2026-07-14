class_name TrafficLight
extends Node3D

enum STATE {RED, AMBER, GREEN}

# South Side
@onready var red_light_01: CSGCylinder3D = $RedLight_01
@onready var amber_light_01: CSGCylinder3D = $AmberLight_01
@onready var green_light_01: CSGCylinder3D = $GreenLight_01

# East Side
@onready var red_light_02: CSGCylinder3D = $RedLight_02
@onready var amber_light_02: CSGCylinder3D = $AmberLight_02
@onready var green_light_02: CSGCylinder3D = $GreenLight_02

# West Side
@onready var red_light_03: CSGCylinder3D = $RedLight_03
@onready var amber_light_03: CSGCylinder3D = $AmberLight_03
@onready var green_light_03: CSGCylinder3D = $GreenLight_03

# Street Lamp Light
@onready var omni_light_3d: OmniLight3D = $OmniLight3D

@export_category('Configuration')
@export var change_interval: float = 10.0
@export var amber_to_red_delay: float
@export var emission_strenght: float = 16.0

var traffic_light_state: Dictionary = {
	"west" : STATE.RED,
	"east" : STATE.GREEN,
	"south" : STATE.RED
}
var lamp_state: bool = false

func _process(delta: float) -> void:
	for traffic_light in traffic_light_state:
		_update_state(traffic_light)

func _update_state(state) -> void:
	match traffic_light_state[state]:
		STATE.RED:
			set_emission(STATE.RED, traffic_light_state[state])

func set_emission(color: Color, light) -> void:
	if light:
		var mesh = red_light_01.get_meshes()
		
