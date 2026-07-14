@abstract class_name CivilianCharacterAI
extends CharacterBody3D

# ─────────────────────────────────────────────
#  Signals
# ─────────────────────────────────────────────
signal _damage_taken(damage_amount: float)

# ─────────────────────────────────────────────
#  Constants
# ─────────────────────────────────────────────
const ONESHOT = AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE

# ─────────────────────────────────────────────
#  Exports
# ─────────────────────────────────────────────
@export var movement_speed: float = 1.4          # base walk speed (m/s)
@export var detection_area: Area3D
@export var wander_radius: float = 20.0
@export var minimum_idle_time: float = 2.5
@export var maximum_idle_time: float = 9.0
@export var arrival_distance: float = 0.6
@export var max_health: float = 100.00

## Probability (0-1) that this NPC will initiate conversation when idle near another
@export var social_probability: float = 0.45
## How long a conversation lasts before both parties move on
@export var talk_duration_min: float = 4.0
@export var talk_duration_max: float = 12.0
## Points of interest — NPCs bias their wander toward these world positions
@export var interest_points: Array[Vector3] = []
## Weight (0-1) for pulling destination toward an interest point vs pure random
@export var interest_point_weight: float = 0.55

# ─────────────────────────────────────────────
#  Internal nodes
# ─────────────────────────────────────────────
@onready var navigation_agent: NavigationAgent3D = $NavigationAgent3D
@onready var animation_tree: AnimationTree        = $AnimationTree

# ─────────────────────────────────────────────
#  Animation parameter paths
# ─────────────────────────────────────────────
@onready var animation_paths: Dictionary = {
	"Movement" : "parameters/Movement/blend_position",
	"Talk"     : "parameters/Talk/request",
	"Talk_02" : "parameters/Talk_02/request",
	"Listen" : "parameters/Listen/request"
}

# ─────────────────────────────────────────────
#  States
# ─────────────────────────────────────────────
enum State {
	IDLE,        # standing, waiting
	WALKING,     # moving to a wander destination
	MID_PAUSE,   # brief stop during a walk (checking something, looking around)
	APPROACHING, # walking toward another NPC to talk
	TALKING,     # in conversation with another NPC
}

# ─────────────────────────────────────────────
#  Wander personality — assigned randomly on _ready
# ─────────────────────────────────────────────
enum WanderMode {
	LOITER,   # hangs around a small area, lots of idle time
	PATROL,   # moves between interest points with purpose
	BROWSING, # slow, stops often, covers more ground
}

# ─────────────────────────────────────────────
#  Runtime state
# ─────────────────────────────────────────────
var current_state:   State      = State.IDLE
var wander_mode:     WanderMode = WanderMode.LOITER
var home_position:   Vector3
var idle_timer:      float = 0.0
var talk_timer:      float = 0.0
var pause_timer:     float = 0.0
var current_speed:   float = 0.0   # smoothly lerped toward target_speed
var target_speed:    float = 0.0
var conversation_partner: CivilianCharacterAI = null
var health: float = 100.00

## NPCs currently within the 5 m detection sphere
var nearby_npcs: Array[CivilianCharacterAI] = []

## Guards against two NPCs both trying to initiate at the same tick
var is_in_conversation: bool = false

# Speed scalars per wander mode — multiplied against movement_speed
const SPEED_BY_MODE: Dictionary = {
	WanderMode.LOITER:   0.75,
	WanderMode.PATROL:   1.0,
	WanderMode.BROWSING: 0.55,
}

# Mid-walk pause chance checked each time a new destination is chosen
const PAUSE_CHANCE_BY_MODE: Dictionary = {
	WanderMode.LOITER:   0.25,
	WanderMode.PATROL:   0.08,
	WanderMode.BROWSING: 0.40,
}

# How much wander radius compresses per mode
const RADIUS_SCALE_BY_MODE: Dictionary = {
	WanderMode.LOITER:   0.4,
	WanderMode.PATROL:   1.0,
	WanderMode.BROWSING: 0.75,
}

# ─────────────────────────────────────────────
#  Health & Damage
# ─────────────────────────────────────────────
func take_damage(damage_amount: float) -> void:
	if health - damage_amount <= 0:
		die()
	health -= damage_amount
	_damage_taken.emit(damage_amount)

func die() -> void:
	queue_free()
# ─────────────────────────────────────────────
#  Lifecycle
# ─────────────────────────────────────────────
func _ready() -> void:
	home_position = global_position
	wander_mode   = WanderMode.values()[randi() % WanderMode.size()]

	# Slightly randomise speed per-NPC so crowds don't synchronise
	movement_speed += randf_range(-0.2, 0.2)

	# Wire up detection area signals if assigned
	if detection_area:
		detection_area.body_entered.connect(_on_detection_body_entered)
		detection_area.body_exited.connect(_on_detection_body_exited)

	# Stagger initial idle so all NPCs don't move at frame 0
	idle_timer = randf_range(0.0, maximum_idle_time)
	start_idle()


func _physics_process(delta: float) -> void:
	match current_state:
		State.IDLE:
			_tick_idle(delta)

		State.WALKING:
			_tick_walking(delta)

		State.MID_PAUSE:
			_tick_mid_pause(delta)

		State.APPROACHING:
			_tick_approaching(delta)

		State.TALKING:
			_tick_talking(delta)

# ─────────────────────────────────────────────
#  State: IDLE
# ─────────────────────────────────────────────
func start_idle() -> void:
	current_state = State.IDLE
	target_speed  = 0.0
	velocity      = Vector3.ZERO

	var base_wait := randf_range(minimum_idle_time, maximum_idle_time)
	# Looiterers linger much longer
	if wander_mode == WanderMode.LOITER:
		base_wait *= 1.6
	idle_timer = base_wait

	_set_animation("Movement", 0.0)


func _tick_idle(delta: float) -> void:
	# Smooth deceleration even while idle (feels more natural than instant stop)
	current_speed = move_toward(current_speed, 0.0, delta * 3.0)

	idle_timer -= delta
	if idle_timer > 0.0:
		# While still waiting, check for social opportunity
		_check_social_opportunity()
		return

	choose_new_destination()


func _check_social_opportunity() -> void:
	if is_in_conversation or nearby_npcs.is_empty():
		return
	# Only attempt once per idle cycle (guard with a small timer threshold)
	if idle_timer > 0.5:
		return

	if randf() > social_probability:
		return

	# Find an interruptible partner
	for npc in nearby_npcs:
		if npc == self or npc.is_in_conversation:
			continue
		if npc.current_state in [State.IDLE, State.WALKING]:
			_initiate_conversation(npc)
			return

# ─────────────────────────────────────────────
#  State: WALKING
# ─────────────────────────────────────────────
func choose_new_destination() -> void:
	var destination := _pick_wander_destination()
	navigation_agent.target_position = destination
	current_state = State.WALKING

	target_speed = movement_speed * SPEED_BY_MODE[wander_mode]
	_set_animation("Movement", 0.5)


func _tick_walking(delta: float) -> void:
	if navigation_agent.is_navigation_finished():
		_on_arrived()
		return

	# Check if we should take a mid-walk pause
	if randf() < PAUSE_CHANCE_BY_MODE[wander_mode] * delta * 0.5:
		_start_mid_pause(randf_range(0.8, 2.5))
		return

	_move_along_path(delta)


func _on_arrived() -> void:
	# Small chance to immediately move again (impatient character)
	if wander_mode == WanderMode.PATROL and randf() < 0.3:
		choose_new_destination()
	else:
		start_idle()

# ─────────────────────────────────────────────
#  State: MID_PAUSE
# ─────────────────────────────────────────────
func _start_mid_pause(duration: float) -> void:
	current_state = State.MID_PAUSE
	pause_timer   = duration
	target_speed  = 0.0
	_set_animation("Movement", 0.0)


func _tick_mid_pause(delta: float) -> void:
	current_speed = move_toward(current_speed, 0.0, delta * 4.0)
	pause_timer  -= delta
	if pause_timer <= 0.0:
		# Resume walking to the same destination
		current_state = State.WALKING
		target_speed  = movement_speed * SPEED_BY_MODE[wander_mode]
		_set_animation("Movement", 0.5)

# ─────────────────────────────────────────────
#  State: APPROACHING (social walk toward target NPC)
# ─────────────────────────────────────────────
func _initiate_conversation(target: CivilianCharacterAI) -> void:
	if is_in_conversation or target.is_in_conversation:
		return

	is_in_conversation       = true
	target.is_in_conversation = true
	conversation_partner      = target
	target.conversation_partner = self

	current_state        = State.APPROACHING
	target.current_state = State.APPROACHING

	# Both approach each other's position
	navigation_agent.target_position        = target.global_position
	target.navigation_agent.target_position = global_position

	target_speed       = movement_speed * 0.8
	target.target_speed = target.movement_speed * 0.8

	_set_animation("Movement", 0.4)
	target._set_animation("Movement", 0.4)


func _tick_approaching(delta: float) -> void:
	if conversation_partner == null:
		start_idle()
		return

	var dist := global_position.distance_to(conversation_partner.global_position)

	if dist <= 1.8 or navigation_agent.is_navigation_finished():
		# Close enough — start talking (initiator only triggers this; partner
		# transitions when they detect they are close enough too)
		if current_state == State.APPROACHING:
			_start_talking()
		return

	_move_along_path(delta)


func _start_talking() -> void:
	current_state = State.TALKING
	velocity      = Vector3.ZERO
	target_speed  = 0.0

	var duration := randf_range(talk_duration_min, talk_duration_max)
	talk_timer = duration

	if conversation_partner and conversation_partner.current_state != State.TALKING:
		conversation_partner.current_state = State.TALKING
		conversation_partner.talk_timer    = duration

	_set_animation("Talk", ONESHOT)
	if conversation_partner:
		conversation_partner._set_animation("Talk", ONESHOT)

# ─────────────────────────────────────────────
#  State: TALKING
# ─────────────────────────────────────────────
func _tick_talking(delta: float) -> void:
	# Face partner while talking
	if conversation_partner:
		var look_target := Vector3(
			conversation_partner.global_position.x,
			global_position.y,
			conversation_partner.global_position.z
		)
		var target_angle := global_position.direction_to(look_target).signed_angle_to(
			-global_transform.basis.z, Vector3.UP
		)
		rotation.y += target_angle * min(delta * 4.0, 1.0)

	talk_timer -= delta
	if talk_timer <= 0.0:
		_end_conversation()


func _end_conversation() -> void:
	is_in_conversation = false

	if conversation_partner:
		conversation_partner.is_in_conversation = false
		conversation_partner.conversation_partner = null
		# Give partner a moment before resuming
		conversation_partner.idle_timer = randf_range(1.0, 3.0)
		conversation_partner.current_state = State.IDLE
		conversation_partner._set_animation("Movement", 0.0)

	conversation_partner = null
	# Resume wandering after a short natural pause
	idle_timer    = randf_range(1.5, 3.5)
	current_state = State.IDLE
	_set_animation("Movement", 0.0)

# ─────────────────────────────────────────────
#  Shared movement helper
# ─────────────────────────────────────────────
func _move_along_path(delta: float) -> void:
	var next_pos  := navigation_agent.get_next_path_position()
	var direction := (next_pos - global_position)
	direction.y = 0.0

	if direction.length_squared() > 0.0001:
		direction = direction.normalized()

		# Smooth rotation — feels organic, not robotic snap
		var target_angle := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_angle, delta * 6.0)

	# Smooth speed with acceleration/deceleration
	current_speed = move_toward(current_speed, target_speed, delta * 2.5)

	velocity.x = direction.x * current_speed
	velocity.z = direction.z * current_speed
	velocity.y = 0.0

	move_and_slide()

	# Blend animation between idle (0) and walk (0.5–1.0) based on actual speed
	var speed_ratio = current_speed / max(movement_speed, 0.01)
	_set_animation("Movement", speed_ratio * 0.5)

# ─────────────────────────────────────────────
#  Destination selection
# ─────────────────────────────────────────────
func _pick_wander_destination() -> Vector3:
	var radius = wander_radius * RADIUS_SCALE_BY_MODE[wander_mode]

	var random_pos := home_position + Vector3(
		randf_range(-radius, radius),
		0.0,
		randf_range(-radius, radius)
	)

	# Pull toward a nearby interest point if any are defined
	if not interest_points.is_empty() and randf() < interest_point_weight:
		var closest_ip   := interest_points[0]
		var closest_dist := global_position.distance_squared_to(closest_ip)
		for ip in interest_points:
			var d := global_position.distance_squared_to(ip)
			if d < closest_dist:
				closest_dist = d
				closest_ip   = ip
		# Blend between random and interest point
		var t := randf_range(0.3, 0.8)
		random_pos = random_pos.lerp(closest_ip, t)

	return random_pos

# ─────────────────────────────────────────────
#  Detection area callbacks
# ─────────────────────────────────────────────
func _on_detection_body_entered(body: Node3D) -> void:
	if body == self:
		return
	if body is CivilianCharacterAI and body not in nearby_npcs:
		nearby_npcs.append(body)


func _on_detection_body_exited(body: Node3D) -> void:
	if body is CivilianCharacterAI:
		nearby_npcs.erase(body)
		# If we were heading toward them and they left range, abort approach
		if body == conversation_partner and current_state == State.APPROACHING:
			is_in_conversation            = false
			conversation_partner          = null
			body.is_in_conversation       = false
			body.conversation_partner     = null
			start_idle()

# ─────────────────────────────────────────────
#  Animation helper
# ─────────────────────────────────────────────
func _set_animation(anim_name: String, value: Variant) -> void:
	if animation_tree and animation_paths.has(anim_name):
		animation_tree.set(animation_paths[anim_name], value)
