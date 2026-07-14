class_name VitalsManager
extends Node

# ══════════════════════════════════════════════════════════════════════════════
# Configuration
# ══════════════════════════════════════════════════════════════════════════════

@export_category("References")
@export var parent: CharacterBody3D

@export_category("Health")
@export var max_health: float = 100.0
@export var critical_threshold: float = 30.0

@export_category("Armour")
@export_range(0.0, 1.0) var armor_factor: float = 0.0

@export_category("Stamina")
@export var max_stamina: float = 100.0
@export var sprint_drain_rate: float = 10.0       # per second while sprinting
@export var vault_stamina_cost: float = 20.0       # flat cost per vault
@export var regen_rate: float = 8.0               # per second when idle
@export var regen_delay: float = 3.0              # seconds before regen starts
@export var sprint_min_stamina: float = 10.0      # below this, cannot start sprint

@export_category("Bleeding")
@export var bleed_rate: float = 2.0               # health lost per second
@export var bleed_damage_threshold: float = 25.0  # single hit to trigger bleed

@export_category("Pain")
@export var max_pain: float = 100.0
@export var pain_decay_rate: float = 3.0          # per second, natural decay

@export_category("Fatigue")
@export var max_fatigue: float = 100.0
@export var fatigue_build_rate: float = 1.5       # per second while active
@export var fatigue_decay_rate: float = 0.4       # per second while at rest
## Fraction of max_stamina lost as sprint drain penalty per fatigue unit (0–1)
@export var fatigue_stamina_penalty: float = 0.005
## Seconds the player must be still before fatigue starts decaying
@export var fatigue_rest_threshold: float = 4.0

@export_category("Limb Damage")
## Leg HP below this fraction disables sprinting entirely on that leg
@export_range(0.0, 1.0) var leg_sprint_disable_threshold: float = 0.40
@export var max_limb_hp: float = 100.0


# ══════════════════════════════════════════════════════════════════════════════
# Constants
# ══════════════════════════════════════════════════════════════════════════════

## Canonical limb names — must match the area_name exported on each HitboxArea.
const LIMB_HEAD      : StringName = &"head"
const LIMB_TORSO     : StringName = &"torso"
const LIMB_LEFT_ARM  : StringName = &"LeftArm"
const LIMB_RIGHT_ARM : StringName = &"RightArm"
const LIMB_LEFT_LEG  : StringName = &"LeftLeg"
const LIMB_RIGHT_LEG : StringName = &"RightLeg"

const LEG_LIMBS : Array[StringName] = [LIMB_LEFT_LEG, LIMB_RIGHT_LEG]
const ARM_LIMBS : Array[StringName] = [LIMB_LEFT_ARM, LIMB_RIGHT_ARM]

# ══════════════════════════════════════════════════════════════════════════════
# Runtime State
# ══════════════════════════════════════════════════════════════════════════════

var health: float
var stamina: float
var pain_level: float  = 0.0
var fatigue: float     = 0.0
var is_bleeding: bool  = false

## Per-limb HP. Populated in _ready() from the LIMB_* constants.
var limb_hp: Dictionary = {}

## Cached per-leg damage fractions, recalculated on every leg hit.
## Drives speed penalty and sprint gate without re-dividing each frame.
var _left_leg_fraction: float  = 1.0
var _right_leg_fraction: float = 1.0

var _stamina_timer: float  = 0.0
var _fatigue_timer: float  = 0.0   # tracks rest time before fatigue decays
var _heal_tween: Tween
var _pain_tween: Tween

# ══════════════════════════════════════════════════════════════════════════════
# Signals
# ══════════════════════════════════════════════════════════════════════════════

signal health_changed(new_value: float, max_value: float)
signal stamina_changed(new_value: float, max_value: float)
signal pain_changed(new_value: float, max_value: float)
signal fatigue_changed(new_value: float, max_value: float)
signal limb_hp_changed(limb: StringName, new_value: float, max_value: float)

## Emitted when a leg crosses into or out of limp territory.
## animation_manager connects here to blend limp animations.
## severity: 0.0 = healthy, 1.0 = maximally impaired
signal leg_condition_changed(limb: StringName, severity: float)

signal bleeding_started
signal bleeding_stopped
signal health_critical
signal healed
signal died

# ══════════════════════════════════════════════════════════════════════════════
# Lifecycle
# ══════════════════════════════════════════════════════════════════════════════

func _ready() -> void:
	health  = max_health
	stamina = max_stamina

	# Initialise every limb to full HP
	for limb in [LIMB_HEAD, LIMB_TORSO, LIMB_LEFT_ARM, LIMB_RIGHT_ARM, LIMB_LEFT_LEG, LIMB_RIGHT_LEG]:
		limb_hp[limb] = max_limb_hp

	_connect_hitboxes()

func _process(delta: float) -> void:
	if not parent:
		return
	_update_stamina(delta)
	_update_bleeding(delta)
	_update_pain(delta)
	_update_fatigue(delta)

# ══════════════════════════════════════════════════════════════════════════════
# Internal: Stamina
# ══════════════════════════════════════════════════════════════════════════════

func _update_stamina(delta: float) -> void:
	if parent.is_sprinting:
		_stamina_timer = 0.0
		# Fatigue increases effective drain: high fatigue = faster stamina loss
		var effective_drain := sprint_drain_rate + (fatigue * fatigue_stamina_penalty * sprint_drain_rate)
		stamina = maxf(stamina - effective_drain * delta, 0.0)
		stamina_changed.emit(stamina, max_stamina)

		if stamina <= 0.0:
			parent.is_sprinting = false
	else:
		_stamina_timer += delta
		if _stamina_timer >= regen_delay and stamina < max_stamina:
			stamina = minf(stamina + regen_rate * delta, max_stamina)
			stamina_changed.emit(stamina, max_stamina)

# ══════════════════════════════════════════════════════════════════════════════
# Internal: Bleeding
# ══════════════════════════════════════════════════════════════════════════════

func _update_bleeding(delta: float) -> void:
	if not is_bleeding:
		return
	health = maxf(health - bleed_rate * delta, 0.0)
	health_changed.emit(health, max_health)

	if health <= critical_threshold:
		health_critical.emit()
	if health <= 0.0:
		died.emit()

# ══════════════════════════════════════════════════════════════════════════════
# Internal: Pain
# ══════════════════════════════════════════════════════════════════════════════

func _update_pain(delta: float) -> void:
	if pain_level <= 0.0:
		return
	pain_level = maxf(pain_level - pain_decay_rate * delta, 0.0)
	pain_changed.emit(pain_level, max_pain)

# ══════════════════════════════════════════════════════════════════════════════
# Internal: Fatigue
# ══════════════════════════════════════════════════════════════════════════════

func _update_fatigue(delta: float) -> void:
	var is_active = parent.is_sprinting or parent.velocity.length_squared() > 0.1

	if is_active:
		_fatigue_timer = 0.0
		if fatigue < max_fatigue:
			fatigue = minf(fatigue + fatigue_build_rate * delta, max_fatigue)
			fatigue_changed.emit(fatigue, max_fatigue)
	else:
		# Only begin decaying after the player has been at rest long enough
		_fatigue_timer += delta
		if _fatigue_timer >= fatigue_rest_threshold and fatigue > 0.0:
			fatigue = maxf(fatigue - fatigue_decay_rate * delta, 0.0)
			fatigue_changed.emit(fatigue, max_fatigue)

# ══════════════════════════════════════════════════════════════════════════════
# Internal: Limb helpers
# ══════════════════════════════════════════════════════════════════════════════

func _apply_limb_damage(limb: StringName, damage: float) -> void:
	limb_hp[limb] = maxf(limb_hp[limb] - damage, 0.0)
	limb_hp_changed.emit(limb, limb_hp[limb], max_limb_hp)

	if limb in LEG_LIMBS:
		_recalculate_leg_state(limb)

func _recalculate_leg_state(limb: StringName) -> void:
	var fraction = limb_hp[limb] / max_limb_hp

	if limb == LIMB_LEFT_LEG:
		_left_leg_fraction = fraction
	else:
		_right_leg_fraction = fraction

	# Severity is the inverse of the HP fraction — 0.0 healthy, 1.0 destroyed
	var severity = 1.0 - fraction
	leg_condition_changed.emit(limb, severity)

# ══════════════════════════════════════════════════════════════════════════════
# Internal: Hitbox wiring
# ══════════════════════════════════════════════════════════════════════════════

func _connect_hitboxes() -> void:
	if not parent:
		push_warning("VitalsManager: 'parent' export is not assigned in the Inspector.")
		return

	if not parent.hitbox_manager:
		push_warning("VitalsManager: parent.hitbox_manager is null — check the export is assigned in the Inspector.")
		return

	for hitbox in parent.hitbox_manager.hitboxes:
		if not hitbox.damage_taken.is_connected(_on_hitbox_damage):
			hitbox.damage_taken.connect(_on_hitbox_damage)
			print("VitalsManager: connected -> ", hitbox.area_name)

# ══════════════════════════════════════════════════════════════════════════════
# Internal: Damage routing
# ══════════════════════════════════════════════════════════════════════════════

## Central handler for all incoming HitboxArea damage events.
## Routes the hit to limb tracking then applies global vitals effects.
func _on_hitbox_damage(area: StringName, factored_damage: float) -> void:
	# Armour mitigation on the final factored value
	var mitigated := factored_damage * (1.0 - clampf(armor_factor, 0.0, 1.0))

	# Update the struck limb's individual HP
	if limb_hp.has(area):
		_apply_limb_damage(area, mitigated)

	# Global health pool always takes the hit
	take_damage_raw(mitigated)

# ══════════════════════════════════════════════════════════════════════════════
# Public API: Queries
# ══════════════════════════════════════════════════════════════════════════════

## Returns true if the player has enough stamina to begin or continue sprinting,
## AND neither leg is damaged below the sprint-disable threshold.
func can_sprint() -> bool:
	if stamina <= sprint_min_stamina:
		return false
	if _left_leg_fraction < leg_sprint_disable_threshold:
		return false
	if _right_leg_fraction < leg_sprint_disable_threshold:
		return false
	return true

## Returns true if the player has enough stamina to vault.
func can_vault() -> bool:
	return stamina >= vault_stamina_cost

## Returns a 0.0–1.0 speed multiplier based on the worst leg condition.
## 1.0 = full speed, 0.0 = unable to move. Feed this into CharacterController
## as a top-speed scalar. Only applies when above sprint_disable_threshold;
## below that, can_sprint() blocks sprinting instead.
func get_leg_speed_factor() -> float:
	var worst := minf(_left_leg_fraction, _right_leg_fraction)
	# Remap: full HP (1.0) → 1.0 speed, threshold HP → 1.0 speed (no penalty yet),
	# below threshold down to 0 → scales from 1.0 to a minimum of 0.2
	if worst >= leg_sprint_disable_threshold:
		# Scale smoothly from full HP down to threshold: no speed penalty above threshold
		var t := (worst - leg_sprint_disable_threshold) / (1.0 - leg_sprint_disable_threshold)
		return lerpf(0.65, 1.0, t)
	else:
		# Below threshold: sprint is already gated; cap walk speed further
		var t := worst / leg_sprint_disable_threshold
		return lerpf(0.2, 0.65, t)

## Returns pain as 0.0–1.0, ready to multiply against sway and ADS speed.
func get_pain_normalised() -> float:
	return pain_level / max_pain

## Returns fatigue as 0.0–1.0.
func get_fatigue_normalised() -> float:
	return fatigue / max_fatigue

## Returns the HP of a specific limb.
func get_limb_hp(limb: StringName) -> float:
	return limb_hp.get(limb, 0.0)

# ══════════════════════════════════════════════════════════════════════════════
# Public API: Actions
# ══════════════════════════════════════════════════════════════════════════════

## Applies damage directly to global health without routing through limb logic.
## Used internally by _on_hitbox_damage after limb accounting is done.
## Can also be called externally for non-localised damage (explosions, drowning).
func take_damage_raw(mitigated: float) -> void:
	health = maxf(health - mitigated, 0.0)
	health_changed.emit(health, max_health)

	if mitigated >= bleed_damage_threshold and not is_bleeding:
		is_bleeding = true
		bleeding_started.emit()

	pain_level = minf(pain_level + mitigated, max_pain)
	pain_changed.emit(pain_level, max_pain)

	if health <= critical_threshold:
		health_critical.emit()
	if health <= 0.0:
		died.emit()

## Heals global health over a duration. Cancels any in-progress heal tween.
func heal(heal_value: float, duration: float) -> void:
	if _heal_tween and _heal_tween.is_valid():
		_heal_tween.kill()

	var target := minf(health + heal_value, max_health)

	_heal_tween = create_tween()
	_heal_tween.tween_method(_apply_heal, health, target, duration)
	_heal_tween.tween_callback(healed.emit)

## Stops bleeding. Does not restore health.
func apply_bandage() -> void:
	if not is_bleeding:
		return
	is_bleeding = false
	bleeding_stopped.emit()

## Suppresses pain toward a target level over a duration via tween.
## Natural decay continues after the tween completes.
func suppress_pain(suppress_to: float, duration: float) -> void:
	if _pain_tween and _pain_tween.is_valid():
		_pain_tween.kill()

	var target := clampf(suppress_to, 0.0, pain_level)

	_pain_tween = create_tween()
	_pain_tween.tween_method(_apply_pain_suppress, pain_level, target, duration)

## Deducts a flat stamina cost (e.g. vaulting). Returns false if unaffordable.
func spend_stamina(cost: float) -> bool:
	if stamina < cost:
		return false
	stamina = maxf(stamina - cost, 0.0)
	_stamina_timer = 0.0
	stamina_changed.emit(stamina, max_stamina)
	return true

## Resets all vitals and limb HP to full. Kills active tweens.
func reset() -> void:
	if _heal_tween and _heal_tween.is_valid():
		_heal_tween.kill()
	if _pain_tween and _pain_tween.is_valid():
		_pain_tween.kill()

	health      = max_health
	stamina     = max_stamina
	pain_level  = 0.0
	fatigue     = 0.0
	is_bleeding = false

	for limb in limb_hp.keys():
		limb_hp[limb] = max_limb_hp
		limb_hp_changed.emit(limb, max_limb_hp, max_limb_hp)

	_left_leg_fraction  = 1.0
	_right_leg_fraction = 1.0

	health_changed.emit(health, max_health)
	stamina_changed.emit(stamina, max_stamina)
	pain_changed.emit(pain_level, max_pain)
	fatigue_changed.emit(fatigue, max_fatigue)

# ══════════════════════════════════════════════════════════════════════════════
# Private: Tween targets
# ══════════════════════════════════════════════════════════════════════════════

func _apply_heal(value: float) -> void:
	health = value
	health_changed.emit(health, max_health)

func _apply_pain_suppress(value: float) -> void:
	pain_level = value
	pain_changed.emit(pain_level, max_pain)
