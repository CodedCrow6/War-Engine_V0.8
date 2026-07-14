class_name PIDController
extends Resource

@export var proportional_gain: float = 1.0
@export var integral_gain: float = 0.1
@export var derivative_gain: float = 0.01
@export var output_min: float = -1.0
@export var output_max: float = 1.0
@export var integral_saturation: float = 1.0

var integration_stored: float = 0.0

func reset():
	integration_stored = 0.0

func update(dt: float, current_value: float, target_value: float, velocity: float) -> float:
	if dt <= 0: return 0.0
	
	var error: float = target_value - current_value
	var p: float = proportional_gain * error
	
	integration_stored = clamp(integration_stored + (error * dt), -integral_saturation, integral_saturation)
	var i: float = integral_gain * integration_stored
	
	var d: float = derivative_gain * -velocity
	
	var result: float = p + i + d
	return clamp(result, output_min, output_max)

func update_angle(dt: float, current_angle: float, target_angle: float, velocity: float) -> float:
	if dt <= 0: return 0.0
	
	var error: float = angle_difference(target_angle, current_angle)
	var p: float = proportional_gain * error
	
	integration_stored = clamp(integration_stored + (error * dt), -integral_saturation, integral_saturation)
	var i: float = integral_gain * integration_stored
	
	var d: float = derivative_gain * -velocity
	
	var result: float = p + i + d
	return clamp(result, output_min, output_max)

func angle_difference(a: float, b: float) -> float:
	return fmod((a - b + 540), 360) - 180
