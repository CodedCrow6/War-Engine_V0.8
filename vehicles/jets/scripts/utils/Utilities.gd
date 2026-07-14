class_name Utilities
extends RefCounted

static func move_to(value: float, target: float, speed: float, delta: float, min_val: float = 0.0, max_val: float = 1.0) -> float:
	var diff: float = target - value
	var delta_change: float = clamp(diff, -speed * delta, speed * delta)
	return clamp(value + delta_change, min_val, max_val)

static func scale_6(value: Vector3, pos_x: float, neg_x: float, pos_y: float, neg_y: float, pos_z: float, neg_z: float) -> Vector3:
	var result: Vector3 = value
	if result.x > 0:
		result.x *= pos_x
	elif result.x < 0:
		result.x *= neg_x
		
	if result.y > 0:
		result.y *= pos_y
	elif result.y < 0:
		result.y *= neg_y
		
	if result.z > 0:
		result.z *= pos_z
	elif result.z < 0:
		result.z *= neg_z
		
	return result

static func map_angle_to_180(angle: float) -> float:
	if angle > 180:
		angle -= 360
	return angle

static func first_order_intercept(shooter_position: Vector3, shooter_velocity: Vector3, shot_speed: float, target_position: Vector3, target_velocity: Vector3) -> Vector3:
	var target_relative_position: Vector3 = target_position - shooter_position
	var target_relative_velocity: Vector3 = target_velocity - shooter_velocity
	var t: float = first_order_intercept_time(shot_speed, target_relative_position, target_relative_velocity)
	return target_position + t * target_relative_velocity

static func first_order_intercept_time(shot_speed: float, target_relative_position: Vector3, target_relative_velocity: Vector3) -> float:
	var velocity_squared: float = target_relative_velocity.length_squared()
	if velocity_squared < 0.001:
		return 0.0
	
	var a: float = velocity_squared - (shot_speed * shot_speed)
	
	if abs(a) < 0.001:
		var t: float = -target_relative_position.length_squared() / (2.0 * target_relative_velocity.dot(target_relative_position))
		return max(t, 0.0)
		
	var b: float = 2.0 * target_relative_velocity.dot(target_relative_position)
	var c: float = target_relative_position.length_squared()
	var determinant: float = (b * b) - (4.0 * a * c)
	
	if determinant > 0.0:
		var t1: float = (-b + sqrt(determinant)) / (2.0 * a)
		var t2: float = (-b - sqrt(determinant)) / (2.0 * a)
		if t1 > 0.0:
			if t2 > 0.0:
				return min(t1, t2)
			else:
				return t1
		else:
			return max(t2, 0.0)
	elif determinant < 0.0:
		return 0.0
	else:
		return max(-b / (2.0 * a), 0.0)

static func transform_angle(angle: float, fov: float, pixel_height: float) -> float:
	return (tan(angle) / tan(fov / 2.0)) * pixel_height / 2.0
