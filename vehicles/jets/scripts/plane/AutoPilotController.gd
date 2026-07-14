class_name AutopilotController
extends Node3D

# ============================================================================
# AUTOPILOT MODE ENUMERATIONS
# ============================================================================

## Current high-level autopilot operational mode.
enum AutopilotMode { 
	IDLE,       ## No active automation; plane responds to manual/AI input only.
	TAKEOFF,    ## Automated takeoff sequence from runway to climb-out.
	LANDING,    ## Automated approach, flare, and touchdown sequence.
	NAVIGATE    ## En-route navigation holding heading, altitude, or speed.
}

## Sub-state machine for the TAKEOFF mode progression.
enum TakeoffState { 
	IDLE,           ## Waiting for StartTakeoff() command.
	START_TAKEOFF,  ## Full throttle, maintaining zero pitch on runway.
	ROTATE,         ## Pitching up to rotation angle until liftoff.
	FINISH_TAKEOFF  ## Climbing at target rate/speed until transition to NAVIGATE.
}

## Sub-state machine for the LANDING mode progression.
enum LandingState { 
	IDLE,      ## Fallback to navigate if landing not yet captured.
	ALIGN,     ## Aligning with runway centerline and glide slope.
	APPROACH,  ## Stabilized descent on localizer/glide path with flaps deployed.
	FLARE,     ## Reducing descent rate for soft touchdown.
	TOUCHDOWN  ## Braking and rollout until idle speed reached.
}

## Pitch control strategy used during NAVIGATE mode.
enum PitchControlMode { 
	PITCH_MODE,        ## Hold absolute nose-up/down angle in degrees.
	FLIGHT_PATH_MODE,  ## Hold flight path vector relative to horizon.
	ALTITUDE_HOLD,     ## Cascade: Altitude PID → Climb Rate PID → Pitch PID.
	CLIMB_RATE_HOLD    ## Direct vertical speed hold in feet per minute.
}

# ============================================================================
# CORE REFERENCES & BEHAVIOR PARAMETERS
# ============================================================================

@export var enabled: bool = false

## Reference to the PlaneController (RigidBody3D) this autopilot manages.
@export var plane_controller: PlaneController

## Current active autopilot mode. Change via Enter*Mode() methods, not directly.
@export var mode: AutopilotMode = AutopilotMode.IDLE

## Input deadzone threshold. Control inputs below this magnitude are zeroed out.
@export var deadzone: float = 0.05

## Maximum bank angle allowed during automated turns. Prevents excessive G-load.
@export var max_roll: float = 30.0

## Pitch error threshold below which heading corrections are applied during turns.
## Prevents simultaneous large pitch and roll commands that could cause departure.
@export var bank_pitch_threshold: float = 10.0

# ============================================================================
# PID CONTROLLER REFERENCES
# Each controller must be assigned a configured PIDController resource in Inspector.
# ============================================================================

## Maintains target pitch angle or flight path. Primary pitch authority.
@export var pitch_hold_controller: PIDController

## Converts target climb rate into required pitch attitude.
@export var climb_rate_controller: PIDController

## Converts altitude error into target climb rate for ALTITUDE_HOLD mode.
@export var altitude_hold_controller: PIDController

## Maintains target airspeed by modulating throttle position.
@export var speed_hold_controller: PIDController

## Converts heading error into target bank angle for coordinated turns.
@export var turn_bank_controller: PIDController

## Maintains target bank/roll angle. Inner loop for turn_bank_controller.
@export var roll_controller: PIDController

## Eliminates sideslip (yaw AoA) during turns for coordinated flight.
@export var yaw_slip_controller: PIDController

## Maintains absolute compass heading. Used during flare/touchdown alignment.
@export var yaw_heading_controller: PIDController

## Maintains target glide slope angle during landing approach.
@export var glide_slope_controller: PIDController

## Corrects lateral cross-track error relative to runway centerline.
@export var cross_track_controller: PIDController

# ============================================================================
# REAL-TIME STATE VARIABLES (Not exported - updated each physics tick)
# ============================================================================

var current_heading: float = 0.0          ## Current magnetic heading in degrees (-180 to 180).
var current_flight_path: float = 0.0      ## Current flight path angle relative to horizon (degrees).
var takeoff_state: TakeoffState = TakeoffState.IDLE
var landing_state: LandingState = LandingState.IDLE
var navigate_pitch_mode: PitchControlMode = PitchControlMode.FLIGHT_PATH_MODE

# ============================================================================
# TAKEOFF CONFIGURATION
# All speed values in knots, angles in degrees, rates in feet per minute.
# ============================================================================

## Airspeed at which rotation (pitch-up) begins during takeoff roll.
@export var takeoff_rotation_speed_kts: float = 100.0

## Target pitch angle during rotation phase until liftoff.
@export var takeoff_rotation_angle: float = 10.0

## Target airspeed to maintain during initial climb after liftoff.
@export var takeoff_target_speed_kts: float = 150.0

## Target climb rate during finish_takeoff phase before transitioning to NAVIGATE.
@export var finish_takeoff_climb_rate_fpm: float = 500.0

## Minimum AGL altitude required before transitioning from TAKEOFF to NAVIGATE.
@export var finish_takeoff_min_agl_ft: float = 500.0

## Minimum airspeed required before transitioning from TAKEOFF to NAVIGATE.
@export var finish_takeoff_min_speed_kts: float = 150.0

var runway_altitude: float = 0.0  ## Cached runway elevation in feet for AGL calculations.

# ============================================================================
# NAVIGATION CONFIGURATION
# ============================================================================

## Target compass heading to maintain during NAVIGATE mode.
@export var target_heading: float = 0.0

## Target altitude in feet for ALTITUDE_HOLD pitch mode.
@export var target_altitude_ft: float = 1000.0

## Target airspeed in knots for speed hold throttle control.
@export var target_speed_kts: float = 200.0

## Target climb rate in fpm for CLIMB_RATE_HOLD pitch mode.
@export var target_climb_rate_fpm: float = 0.0

## Target absolute pitch angle for PITCH_MODE.
@export var target_pitch: float = 0.0

# ============================================================================
# LANDING CONFIGURATION
# Critical parameters for automated ILS-style approach and landing.
# ============================================================================

## Array of Runway nodes available for landing capture. Assign in Inspector.
@export var runways: Array[Node3D] = []

## Target approach speed during final approach and flare phases.
@export var approach_speed_kts: float = 120.0

## Ideal glide slope angle in degrees (standard ILS is 3.0°).
@export var ideal_glide_slope: float = 3.0

## Altitude AGL at which flare maneuver begins.
@export var flare_start_altitude_ft: float = 50.0

## Initial descent rate at start of flare (negative = descending).
@export var flare_descent_start_fpm: float = -700.0

## Final descent rate at touchdown end of flare.
@export var flare_descent_end_fpm: float = -200.0

## Maximum distance from runway threshold to begin landing approach.
@export var approach_distance: float = 1000.0

## Maximum allowable cross-track deviation during approach before abort.
@export var approach_max_cross_track_error: float = 50.0

## Minimum acceptable glide slope during approach capture.
@export var approach_min_glide_slope: float = 2.5

## Maximum acceptable glide slope during approach capture.
@export var approach_max_glide_slope: float = 3.5

## Maximum angle-off-runway-heading allowed during approach capture.
@export var approach_max_angle: float = 10.0

## Minimum distance from runway for valid landing capture.
@export var capture_min_distance: float = 500.0

## Maximum distance from runway for valid landing capture.
@export var capture_max_distance: float = 5000.0

## Maximum angle-off-runway for valid landing capture.
@export var capture_max_angle: float = 30.0

## Minimum glide slope for valid landing capture.
@export var capture_min_glide_slope: float = 2.0

## Maximum glide slope for valid landing capture.
@export var capture_max_glide_slope: float = 4.0

## Cross-track error threshold triggering automatic landing abort.
@export var abort_approach_max_cross_track_error: float = 100.0

## Below this glide slope, landing is aborted as unsafe.
@export var abort_approach_min_glide_slope: float = 1.0

## Above this glide slope, landing is aborted as too steep.
@export var abort_approach_max_glide_slope: float = 5.0

## Angle-off-runway threshold triggering automatic landing abort.
@export var abort_approach_max_angle: float = 20.0

# ============================================================================
# LANDING RUNTIME STATE (Not exported)
# ============================================================================

var selected_runway: Node3D = null
var touchdown_position: Vector3 = Vector3.ZERO
var touchdown_direction: Vector3 = Vector3.ZERO
var current_landing_distance: float = 0.0
var current_landing_cross_track: float = 0.0
var current_landing_altitude: float = 0.0
var current_glide_slope: float = 0.0
var current_landing_angle: float = 0.0
var current_landing_heading: float = 0.0

# ============================================================================
# MAIN PHYSICS LOOP
# Dispatches to appropriate mode handler each fixed timestep.
# ============================================================================

func _physics_process(delta: float):
	if !plane_controller: return
	update_plane_data(delta)
	
	match mode:
		AutopilotMode.IDLE:
			pass  ## No automation active
		AutopilotMode.TAKEOFF:
			handle_takeoff(delta)
		AutopilotMode.NAVIGATE:
			handle_navigate(delta)
		AutopilotMode.LANDING:
			handle_landing(delta)

# ============================================================================
# PLANE DATA SAMPLING
# Extracts heading and flight path from plane state each tick.
# ============================================================================

func update_plane_data(_delta: float):
	var plane_dir: Vector3 = plane_controller.global_transform.basis.z
	var plane_2d_dir: Vector3 = Vector3(plane_dir.x, 0, plane_dir.z).normalized()
	current_heading = rad_to_deg(atan2(-plane_2d_dir.x, -plane_2d_dir.z))
	
	var vel_dir: Vector3 = plane_controller.linear_velocity.normalized()
	current_flight_path = 90 - rad_to_deg(Vector3.UP.angle_to(vel_dir))

# ============================================================================
# CONTROL INPUT INTERFACE
# Applies deadzone and axis inversion before forwarding to plane.
# ============================================================================

func set_control_input(input: Vector3):
	input.x = apply_deadzone(-input.x)  ## Invert pitch for correct joystick convention
	input.y = apply_deadzone(input.y)   ## Yaw unchanged
	input.z = apply_deadzone(-input.z)  ## Invert roll for correct joystick convention
	plane_controller.set_control_input(input)

func apply_deadzone(input: float) -> float:
	if abs(input) < deadzone: return 0.0
	return input

# ============================================================================
# TAKEOFF STATE MACHINE
# ============================================================================

func handle_takeoff(delta: float):
	match takeoff_state:
		TakeoffState.START_TAKEOFF:
			## Full throttle, hold wings level and zero pitch on runway
			plane_controller.set_throttle_input(1.0)
			var pitch_input: float = pitch_hold_controller.update(
				delta, 
				plane_controller.pitch_yaw_roll.x, 
				0.0, 
				-plane_controller.local_angular_velocity.x * rad_to_deg(1.0)
			)
			set_control_input(Vector3(pitch_input, 0, 0))
			if plane_controller.local_velocity.z * Units.meters_to_knots > takeoff_rotation_speed_kts:
				takeoff_state = TakeoffState.ROTATE
				
		TakeoffState.ROTATE:
			## Maintain full throttle, pitch up to rotation angle
			plane_controller.set_throttle_input(1.0)
			var pitch_input: float = pitch_hold_controller.update(
				delta, 
				plane_controller.pitch_yaw_roll.x, 
				takeoff_rotation_angle, 
				-plane_controller.local_angular_velocity.x * rad_to_deg(1.0)
			)
			set_control_input(Vector3(pitch_input, 0, 0))
			if !plane_controller.grounded:
				takeoff_state = TakeoffState.FINISH_TAKEOFF
				
		TakeoffState.FINISH_TAKEOFF:
			## Speed hold + climb rate hold until safe altitude/speed reached
			set_throttle_speed_hold(delta, takeoff_target_speed_kts)
			var pitch_input: float = climb_rate_controller.update(
				delta, 
				plane_controller.linear_velocity.y * Units.meters_to_feet * 60, 
				finish_takeoff_climb_rate_fpm, 
				plane_controller.local_g_force.y * Units.meters_to_feet * 60
			)
			set_control_input(Vector3(pitch_input, 0, 0))
			var alt_ft: float = plane_controller.global_position.y * Units.meters_to_feet
			var target_alt: float = finish_takeoff_min_agl_ft + runway_altitude
			if alt_ft >= target_alt and plane_controller.local_velocity.z * Units.meters_to_knots >= finish_takeoff_min_speed_kts:
				enter_navigate_mode()

# ============================================================================
# NAVIGATION LOGIC
# ============================================================================

func handle_navigate(delta: float):
	set_throttle_speed_hold(delta, target_speed_kts)
	var yaw_rate: float = plane_controller.local_angular_velocity.y * rad_to_deg(1.0)
	var target_hdg: float = Utilities.map_angle_to_180(target_heading)
	
	var pitch_input: float = calculate_navigate_pitch_control(delta)
	var roll_input: float = calculate_roll_bank(delta, target_hdg)
	var yaw_input: float = yaw_slip_controller.update(
		delta, 
		-plane_controller.angle_of_attack_yaw * rad_to_deg(1.0), 
		0.0, 
		yaw_rate
	)
	
	set_control_input(Vector3(pitch_input, yaw_input, roll_input))

func calculate_navigate_pitch_control(delta: float) -> float:
	match navigate_pitch_mode:
		PitchControlMode.PITCH_MODE:
			return pitch_hold_controller.update(
				delta, 
				plane_controller.pitch_yaw_roll.x, 
				target_pitch, 
				-plane_controller.local_angular_velocity.x * rad_to_deg(1.0)
			)
		PitchControlMode.FLIGHT_PATH_MODE:
			return pitch_hold_controller.update(
				delta, 
				current_flight_path, 
				target_pitch, 
				current_flight_path
			)
		PitchControlMode.ALTITUDE_HOLD:
			var alt_ft: float = plane_controller.global_position.y * Units.meters_to_feet
			var vert_speed_fpm: float = plane_controller.linear_velocity.y * Units.meters_to_feet * 60
			var target_climb: float = altitude_hold_controller.update(
				delta, alt_ft, target_altitude_ft, vert_speed_fpm
			)
			return climb_rate_controller.update(
				delta, 
				vert_speed_fpm, 
				target_climb, 
				plane_controller.local_g_force.y * Units.meters_to_feet * 60
			)
		PitchControlMode.CLIMB_RATE_HOLD:
			return climb_rate_controller.update(
				delta, 
				plane_controller.linear_velocity.y * Units.meters_to_feet * 60, 
				target_climb_rate_fpm, 
				plane_controller.local_g_force.y * Units.meters_to_feet * 60
			)
	return 0.0

func calculate_roll_bank(delta: float, target_hdg: float) -> float:
	var heading: float = plane_controller.pitch_yaw_roll.y
	var turn_rate: float = plane_controller.local_angular_velocity.y * rad_to_deg(1.0)
	var roll_target: float = turn_bank_controller.update_angle(
		delta, heading, target_hdg, turn_rate
	)
	return roll_controller.update(
		delta, 
		plane_controller.pitch_yaw_roll.z, 
		roll_target, 
		-plane_controller.local_angular_velocity.z * rad_to_deg(1.0)
	)

func set_throttle_speed_hold(delta: float, target_speed: float):
	var speed: float = plane_controller.local_velocity.z * Units.meters_to_knots
	var accel: float = plane_controller.local_g_force.z * Units.meters_to_knots
	var throttle: float = speed_hold_controller.update(delta, speed, target_speed, accel)
	plane_controller.set_throttle_input(throttle)

# ============================================================================
# LANDING STATE MACHINE
# ============================================================================

func handle_landing(delta: float):
	update_landing_data(delta)
	match landing_state:
		LandingState.IDLE:
			handle_navigate(delta)  ## Fallback to navigate until runway captured
		LandingState.ALIGN:
			handle_landing_align(delta)
		LandingState.APPROACH:
			handle_landing_approach(delta)
		LandingState.FLARE:
			handle_landing_flare(delta)
		LandingState.TOUCHDOWN:
			handle_landing_touchdown(delta)

func update_landing_data(_delta: float):
	if !selected_runway: return
	
	var plane_pos: Vector3 = plane_controller.global_position
	var plane_vel_dir: Vector3 = plane_controller.linear_velocity.normalized()
	
	var runway_dir: Vector3 = selected_runway.global_transform.basis.z
	var runway_pos: Vector3 = selected_runway.global_position
	
	var diff: Vector3 = touchdown_position - plane_pos
	var diff_2d: Vector3 = Vector3(diff.x, 0, diff.z)
	
	current_landing_distance = diff_2d.length()
	
	var cross_dir: Vector3 = runway_dir.cross(Vector3.UP).normalized()
	current_landing_cross_track = diff_2d.dot(cross_dir)
	
	var error: Vector3 = touchdown_position - plane_pos
	var glide_dir: Vector3 = error.normalized()
	current_glide_slope = calculate_glide_slope(runway_dir, glide_dir)
	
	current_landing_heading = rad_to_deg(atan2(-runway_dir.x, -runway_dir.z))
	current_landing_altitude = -error.y
	current_landing_angle = rad_to_deg(Vector3.UP.angle_to(plane_vel_dir.cross(runway_dir)))

func calculate_glide_slope(runway_dir: Vector3, glide_dir: Vector3) -> float:
	var axis: Vector3 = runway_dir.cross(Vector3.DOWN).normalized()
	var runway_proj: Vector3 = runway_dir.project(axis)
	var glide_proj: Vector3 = glide_dir.project(axis)
	return rad_to_deg(runway_proj.signed_angle_to(glide_proj, axis))

func handle_landing_align(delta: float):
	set_throttle_speed_hold(delta, approach_speed_kts)
	steer_landing_approach(delta)
	
	var cross_check: bool = abs(current_landing_cross_track) < approach_max_cross_track_error
	var slope_check: bool = current_glide_slope > approach_min_glide_slope and current_glide_slope < approach_max_glide_slope
	var angle_check: bool = current_landing_angle < approach_max_angle
	
	if cross_check and slope_check and angle_check:
		landing_state = LandingState.APPROACH
	elif current_landing_distance < approach_distance:
		abort_landing_to_takeoff()

func handle_landing_approach(delta: float):
	set_throttle_speed_hold(delta, approach_speed_kts)
	steer_landing_approach(delta)
	
	if !plane_controller.flaps_deployed:
		plane_controller.toggle_flaps()
		
	var alt_ft: float = current_landing_altitude * Units.meters_to_feet
	if check_landing_abort():
		abort_landing_to_takeoff()
	elif alt_ft <= flare_start_altitude_ft or current_landing_distance < 0:
		landing_state = LandingState.FLARE

func handle_landing_flare(delta: float):
	set_throttle_speed_hold(delta, approach_speed_kts)
	var target_hdg: float = calculate_cross_track_target(
		delta, current_landing_heading, current_landing_cross_track, 0.0
	)
	
	var alt_ft: float = current_landing_altitude * Units.meters_to_feet
	var flare_t: float = clamp(inverse_lerp(flare_start_altitude_ft, 0.0, alt_ft), 0.0, 1.0)
	var descent_rate: float = lerp(flare_descent_start_fpm, flare_descent_end_fpm, flare_t)
	
	var pitch_input: float = climb_rate_controller.update(
		delta, 
		plane_controller.linear_velocity.y * Units.meters_to_feet * 60, 
		descent_rate, 
		plane_controller.local_g_force.y * Units.meters_to_feet * 60
	)
	var roll_input: float = roll_controller.update(
		delta, 
		plane_controller.pitch_yaw_roll.z, 
		0.0, 
		-plane_controller.local_angular_velocity.z * rad_to_deg(1.0)
	)
	var yaw_input: float = yaw_heading_controller.update(
		delta, 
		current_heading, 
		target_hdg, 
		plane_controller.local_angular_velocity.y * rad_to_deg(1.0)
	)
	
	set_control_input(Vector3(pitch_input, yaw_input, roll_input))
	
	if check_landing_abort():
		abort_landing_to_takeoff()
	elif plane_controller.grounded:
		landing_state = LandingState.TOUCHDOWN

func handle_landing_touchdown(delta: float):
	plane_controller.set_throttle_input(-1.0)  ## Reverse thrust / brakes
	var pitch_input: float = pitch_hold_controller.update(
		delta, 
		plane_controller.pitch_yaw_roll.x, 
		0.0, 
		-plane_controller.local_angular_velocity.x * rad_to_deg(1.0)
	)
	var roll_input: float = roll_controller.update(
		delta, 
		plane_controller.pitch_yaw_roll.z, 
		0.0, 
		-plane_controller.local_angular_velocity.z * rad_to_deg(1.0)
	)
	var yaw_input: float = yaw_heading_controller.update(
		delta, 
		current_heading, 
		current_landing_heading, 
		plane_controller.local_angular_velocity.y * rad_to_deg(1.0)
	)
	
	set_control_input(Vector3(pitch_input, yaw_input, roll_input))
	
	if plane_controller.local_velocity.z < 1.0:
		mode = AutopilotMode.IDLE

func steer_landing_approach(delta: float):
	var pitch_rate: float = -plane_controller.local_angular_velocity.x * rad_to_deg(1.0)
	var yaw_rate: float = plane_controller.local_angular_velocity.y * rad_to_deg(1.0)
	
	var target_hdg: float = calculate_cross_track_target(
		delta, current_landing_heading, current_landing_cross_track, 0.0
	)
	var target_fp: float = calculate_glide_slope_target(
		delta, current_glide_slope, ideal_glide_slope, pitch_rate
	)
	
	var pitch_error: float = abs(target_fp - current_flight_path)
	if pitch_error > bank_pitch_threshold:
		target_hdg = current_heading  ## Suppress heading correction during large pitch errors
		
	var pitch_input: float = pitch_hold_controller.update(
		delta, current_flight_path, target_fp, current_flight_path
	)
	var roll_input: float = calculate_roll_bank(delta, target_hdg)
	var yaw_input: float = yaw_slip_controller.update(
		delta, 
		-plane_controller.angle_of_attack_yaw * rad_to_deg(1.0), 
		0.0, 
		yaw_rate
	)
	
	set_control_input(Vector3(pitch_input, yaw_input, roll_input))

func calculate_cross_track_target(delta: float, target_hdg: float, cross_track_error: float, cross_track_vel: float) -> float:
	var bias: float = cross_track_controller.update(delta, cross_track_error, 0.0, cross_track_vel)
	return target_hdg + bias

func calculate_glide_slope_target(delta: float, glide_slope: float, target_gs: float, pitch_rate: float) -> float:
	var bias: float = glide_slope_controller.update(delta, glide_slope, target_gs, pitch_rate)
	return -target_gs + bias

func check_landing_abort() -> bool:
	var cross_check: bool = abs(current_landing_cross_track) > abort_approach_max_cross_track_error
	var slope_check: bool = current_glide_slope < abort_approach_min_glide_slope or current_glide_slope > abort_approach_max_glide_slope
	var angle_check: bool = current_landing_angle > abort_approach_max_angle
	var dist_check: bool = current_landing_distance < approach_distance
	
	return (cross_check or slope_check or angle_check) and dist_check

func abort_landing_to_takeoff():
	mode = AutopilotMode.TAKEOFF
	takeoff_state = TakeoffState.FINISH_TAKEOFF
	runway_altitude = touchdown_position.y * Units.meters_to_feet

# ============================================================================
# MODE TRANSITION HELPERS
# ============================================================================

func enter_navigate_mode():
	mode = AutopilotMode.NAVIGATE
	target_altitude_ft = plane_controller.global_position.y * Units.meters_to_feet
	target_heading = plane_controller.pitch_yaw_roll.y
	navigate_pitch_mode = PitchControlMode.FLIGHT_PATH_MODE

func enter_takeoff_mode():
	if plane_controller.grounded:
		mode = AutopilotMode.TAKEOFF
		takeoff_state = TakeoffState.START_TAKEOFF
		runway_altitude = plane_controller.global_position.y * Units.meters_to_feet

func try_landing_capture():
	if mode != AutopilotMode.LANDING: return
	if landing_state != LandingState.IDLE: return
	
	var best_dist: float = INF
	var best_runway: Node3D = null
	
	for rwy in runways:
		var dist: float = plane_controller.global_position.distance_to(rwy.global_position)
		if dist < best_dist:
			best_dist = dist
			best_runway = rwy
			
	if best_runway:
		selected_runway = best_runway
		touchdown_position = best_runway.global_position
		touchdown_direction = best_runway.global_transform.basis.z
		landing_state = LandingState.ALIGN
