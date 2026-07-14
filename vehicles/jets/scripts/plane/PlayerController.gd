class_name PlayerController
extends Node3D

@export var camera: Camera3D
@export var plane_controller: PlaneController
@export var plane_hud: PlaneHUD
@export var plane_camera: PlaneCamera
@export var plane_weapon_controller: PlaneWeaponController

var control_input: Vector3 = Vector3.ZERO
var ai_controller: AIController
var autopilot_controller: AutopilotController

func _ready():
	set_plane(plane_controller)
	# Capture mouse if desired
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func set_plane(p: PlaneController):
	plane_controller = p
	if plane_controller:
		ai_controller = plane_controller.get_node_or_null("AIController") as AIController
		autopilot_controller = plane_controller.get_node_or_null("AutopilotController") as AutopilotController
		
	if plane_hud:
		plane_hud.set_plane(plane_controller)
		plane_hud.set_camera(camera)
		
	if plane_camera:
		plane_camera.set_plane(plane_controller)
	
	if plane_weapon_controller:
		plane_weapon_controller.set_cannon_input(true)

func should_override_control() -> bool:
	if ai_controller and ai_controller.enabled: return true
	if autopilot_controller and autopilot_controller.enabled:
		plane_hud.update_autopilot_label(true)
		return true
	plane_hud.update_autopilot_label(false)
	return false

func _input(event: InputEvent):
	if !plane_controller: return
	
	if plane_controller.pilot_blackout:
		if event.is_action_pressed("toggle_help"):
			if plane_hud: plane_hud.toggle_help_dialogs()
		return
	
	if event.is_action_pressed("toggle_engine"):
		plane_controller.toggle_engine()
		return
	
	if !plane_controller.engine_on: return
	
	if event.is_action_pressed("toggle_help"):
		if plane_hud: plane_hud.toggle_help_dialogs()
		
	if event.is_action_pressed("toggle_ai"):
		if ai_controller: ai_controller.enabled = !ai_controller.enabled
		if autopilot_controller: autopilot_controller.enabled = !autopilot_controller.enabled
		
	if event.is_action_pressed("fire_missile"):
		plane_weapon_controller.try_fire_missile()
		
	if event.is_action_pressed("toggle_flaps"):
		plane_controller.toggle_flaps()
	
	if event.is_action_pressed("fire"):
		plane_weapon_controller.fire_cannon()

func _physics_process(_delta: float):
	if !plane_controller: return
	if !plane_controller.engine_on: return
	if plane_controller.pilot_blackout:
		control_input = Vector3.ZERO
		plane_controller.set_control_input(Vector3.ZERO)
		plane_controller.set_cannon_input(false)
		return
	if should_override_control(): return
	
	# Flight Controls
	var throttle_val: float = Input.get_axis("throttle_down", "throttle_up")
	plane_controller.set_throttle_input(throttle_val)
	
	var pitch_roll: Vector2 = Input.get_vector("roll_left", "roll_right", "pitch_down", "pitch_up")
	var yaw: float = Input.get_axis("yaw_left", "yaw_right")
	
	control_input = Vector3(pitch_roll.y, yaw, -pitch_roll.x)
	plane_controller.set_control_input(control_input)
	
	plane_controller.set_cannon_input(Input.is_action_pressed("fire_cannon"))
	
	# NOTE: No camera input handling here anymore!
	# PlaneCamera.gd reads mouse directly in _process()
