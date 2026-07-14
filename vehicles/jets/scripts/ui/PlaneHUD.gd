class_name PlaneHUD
extends Control

# --- Update & Timing Settings ---

## The frequency at which expensive calculations (like AoA) are updated.
## Higher values provide smoother updates but increase CPU load.
## Recommended range: 5.0 to 30.0
@export var update_rate: float = 10.0

# --- Color Configuration ---

## The default color for standard HUD elements (text, markers, lines) when no threat is detected.
@export var normal_color: Color = Color.WHITE

## The alert color used for locked targets, missile warnings, and critical status indicators.
@export var lock_color: Color = Color.RED

# --- UI Element References ---

## An array of help/tutorial dialog controls that can be toggled on/off simultaneously.
@export var help_dialogs: Array[Control] = []

## Reference to the custom Compass node/script responsible for displaying heading information.
@export var compass: Node 

## Reference to the custom PitchLadder node/script responsible for displaying pitch and roll attitude.
@export var pitch_ladder: Node 

## The progress bar visualizing the current engine throttle percentage (0-100).
@export var throttle_bar: TextureProgressBar

## The central crosshair or reference point of the HUD, typically aligned with the aircraft's nose.
@export var hud_center: Control

## A marker indicating the current velocity vector direction relative to the aircraft's orientation.
@export var velocity_marker: Control

# --- Data Display Labels ---

## Label displaying the current airspeed (converted to knots).
@export var airspeed_label: Label

## Label displaying the current throttle setting as a numerical value (0.0 - 1.0).
@export var throttle_label: Label

## Label displaying the Angle of Attack (AoA) in degrees.
@export var aoa_label: Label

## Label displaying the current G-force experienced by the aircraft.
@export var gforce_label: Label

@export var autopilot_label: Label

## Label diplaying spool time remaining
@export var spooltime_label: Label

## Label displaying the current altitude (converted to feet).
@export var altitude_label: Label

## Progress bar visualizing the aircraft's remaining health/shield integrity.
@export var health_bar: ProgressBar

# --- Targeting & Weapon Systems ---

## The visual box or bracket surrounding the currently locked or selected target.
@export var target_box: Control

## Label displaying the name or identifier of the current target.
@export var target_name: Label

## Label displaying the distance to the current target in meters.
@export var target_range: Label

## Visual indicator showing the missile lock status or predicted impact point.
@export var missile_lock: Control

## The primary aiming reticle for cannons or unguided weapons.
@export var reticle: Control

## A line element associated with the reticle, possibly for lead calculation or range finding.
@export var reticle_line: Control

## An arrow indicator pointing towards off-screen targets to guide the pilot.
@export var target_arrow: Control

## An arrow indicator pointing towards incoming missiles or threats.
@export var missile_arrow: Control

## The angular threshold (in degrees) beyond which the target arrow becomes visible.
## If the target is within this angle from the center, the arrow hides.
@export var target_arrow_threshold: float = 10.0

## The angular threshold (in degrees) beyond which the missile warning arrow becomes visible.
@export var missile_arrow_threshold: float = 10.0

## The maximum effective range of the aircraft's cannon in meters.
## Used for calculating lead and hit probability.
@export var cannon_range: float = 1000.0

## The muzzle velocity of the cannon bullets in meters per second.
## Used for ballistic calculations and lead estimation.
@export var bullet_speed: float = 1000.0

# --- Status & Warnings ---

## A control element displaying messages from the AI controller (e.g., "Patrolling", "Engaging").
@export var ai_message: Control

## An array of graphical elements (e.g., flashing borders, icons) that activate during missile warnings.
@export var missile_warning_graphics: Array[Node] = []

# --- Internal Variables ---

var plane_controller: PlaneController
var ai_controller: AIController
var self_target: Target
var camera_node: Camera3D
var last_update_time: float = 0.0

func set_plane(p: PlaneController):
	plane_controller = p
	if plane_controller:
		ai_controller = plane_controller.get_node_or_null("AIController") as AIController
		self_target = plane_controller.get_node_or_null("Target") as Target
		if compass: compass.set_plane(plane_controller)
		if pitch_ladder: pitch_ladder.set_plane(plane_controller)

func set_camera(cam: Camera3D):
	camera_node = cam
	if compass: compass.set_camera(cam)
	if pitch_ladder: pitch_ladder.set_camera(cam)

func toggle_help_dialogs():
	for dialog in help_dialogs:
		dialog.visible = !dialog.visible

func _process(_delta: float):
	if !plane_controller or !camera_node: return
	
	throttle_bar.value = plane_controller.throttle * 100.0
	
	if !plane_controller.dead:
		update_velocity_marker()
		update_hud_center()
	else:
		hud_center.visible = false
		velocity_marker.visible = false
		
	if ai_controller:
		ai_message.visible = ai_controller.enabled
		
	update_airspeed()
	update_gforce()
	update_throttle()
	update_altitude()
	update_health()
	update_spool_time()
	#update_weapons()
	update_warnings()
	
	if Time.get_ticks_msec() / 1000.0 > last_update_time + (1.0 / update_rate):
		update_aoa()
		update_gforce()
		last_update_time = Time.get_ticks_msec() / 1000.0

func transform_to_hud_space(world_pos: Vector3) -> Vector2:
	var screen_pos: Vector2 = camera_node.unproject_position(world_pos)
	return screen_pos - get_viewport().size / 2.0

func update_velocity_marker():
	var vel_dir: Vector3 = plane_controller.linear_velocity.normalized() if plane_controller.linear_velocity.length_squared() > 1 else plane_controller.global_transform.basis.z
	var hud_pos: Vector2 = transform_to_hud_space(plane_controller.global_position + vel_dir * 10.0)
	# Simple check if it's in front of camera
	if camera_node.is_position_in_frustum(plane_controller.global_position + vel_dir * 10.0):
		velocity_marker.visible = true
		velocity_marker.position = hud_pos
	else:
		velocity_marker.visible = false

func update_hud_center():
	var forward: Vector3 = plane_controller.global_transform.basis.z
	var hud_pos: Vector2 = transform_to_hud_space(plane_controller.global_position + forward * 10.0)
	if camera_node.is_position_in_frustum(plane_controller.global_position + forward * 10.0):
		hud_center.visible = true
		hud_center.position = hud_pos
	else:
		hud_center.visible = false

func update_airspeed():
	var speed: float = plane_controller.local_velocity.z * Units.meters_to_knots
	airspeed_label.text = "%d" % speed

func update_throttle():
	var throttle: float = plane_controller.throttle
	if throttle_label:
		throttle_label.text = str(throttle * 100.00)

func update_spool_time() -> void:
	var spool_progress: float = plane_controller.spool_progress
	if spooltime_label:
		spooltime_label.text = str(spool_progress)

func update_autopilot_label(active: bool) -> void:
	if autopilot_label:
		if active == true:
			autopilot_label.set("theme_override_colors/font_color", Color.GREEN)
		else:
			autopilot_label.set("theme_override_colors/font_color", Color.RED)
			
func update_aoa():
	aoa_label.text = "%.1f AOA" % rad_to_deg(plane_controller.angle_of_attack)

func update_gforce():
	var g: float = plane_controller.local_load_g
	gforce_label.text = "%.1f G" % g

func update_altitude():
	var alt: float = plane_controller.global_position.y * Units.meters_to_feet
	altitude_label.text = "%d" % alt

func update_health():
	health_bar.value = (plane_controller.health / plane_controller.max_health) * 100.0
	#health_text.text = "%d" % plane_controller.health

#func update_weapons():
	#
		##target_box.visible = false
		##missile_lock.visible = false
		#
		#
	#var target_dist: float = plane_controller.global_position.distance_to(plane_controller.target.position)
	#var target_pos: Vector2 = transform_to_hud_space(plane_controller.target.position)
	#var lock_pos: Vector2 = transform_to_hud_space(plane_controller.global_position + plane_controller.missile_lock_direction * target_dist) if !plane_controller.missile_locked else target_pos
	#
	#if camera_node.is_position_in_frustum(plane_controller.target.position):
		#target_box.visible = true
		#target_box.position = target_pos
	#else:
		#target_box.visible = false
		#
	#if plane_controller.missile_tracking and camera_node.is_position_in_frustum(plane_controller.global_position + plane_controller.missile_lock_direction * target_dist):
		#missile_lock.visible = true
		#missile_lock.position = lock_pos
	#else:
		#missile_lock.visible = false
		#
	#var col: Color = lock_color if plane_controller.missile_locked else normal_color
	#target_box.modulate = col
	#target_name.modulate = col
	#target_range.modulate = col
	#missile_lock.modulate = col
	#
	#target_name.text = plane_controller.target.name
	#target_range.text = "%d m" % target_dist
	#
	## Target Arrow Logic (Simplified for Godot Control rotation)
	#var target_dir: Vector3 = (plane_controller.target.position - plane_controller.global_position).normalized()
	#var angle_to_target: float = rad_to_deg(camera_node.global_transform.basis.z.angle_to(target_dir))
	#if angle_to_target > target_arrow_threshold:
		#target_arrow.visible = true
		## Calculate 2D angle on screen
		#var screen_vec: Vector2 = target_pos.normalized()
		#target_arrow.rotation = screen_vec.angle() + PI/2
	#else:
		#target_arrow.visible = false

func update_warnings():
	var incoming: Missile = self_target.get_incoming_missile() if self_target else null
	if incoming:
		missile_arrow.visible = true
		for g in missile_warning_graphics:
			if g is CanvasItem: g.modulate = lock_color
		if pitch_ladder: pitch_ladder.update_color(lock_color)
		if compass: compass.update_color(lock_color)
	else:
		#missile_arrow.visible = false
		for g in missile_warning_graphics:
			if g is CanvasItem: g.modulate = normal_color
		if pitch_ladder: pitch_ladder.update_color(normal_color)
		if compass: compass.update_color(normal_color)
