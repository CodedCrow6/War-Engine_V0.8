class_name InfantryPlayerController
extends CharacterBody3D


@export var walk_speed: float = 3.0
@export var run_speed: float = 5.0
@export var crouch_speed: float = 2.0

@export var jump_velocity: float = 4.0

@export var camera_manager: CameraManager

var speed: float = walk_speed

var is_crouching: bool = false
var is_sprinting: bool = false
var enabled: bool = true

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func get_current_velocity() -> Vector3:
	return velocity

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		camera_manager.handle_mouse_input(event)
	is_crouching = Input.is_action_pressed("crouch")
	is_sprinting = Input.is_action_pressed("sprint")
	
func _physics_process(delta: float) -> void:
	if enabled == true:
		# Add the gravity.
		if not is_on_floor():
			velocity += get_gravity() * delta

		# Handle jump.
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = jump_velocity

		# Get the input direction and handle the movement/deceleration.
		# As good practice, you should replace UI actions with custom gameplay actions.
		var input_dir := Input.get_vector("left", "right", "forward", "backward")
		var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
		if direction:
			velocity.x = direction.x * speed
			velocity.z = direction.z * speed
		else:
			velocity.x = move_toward(velocity.x, 0, speed)
			velocity.z = move_toward(velocity.z, 0, speed)
		update_speed(delta)
		move_and_slide()
	else:
		pass


func update_speed(_delta: float) -> void:
	if is_sprinting:
		speed = run_speed
	if is_crouching:
		speed = crouch_speed
	if is_crouching == false and is_sprinting == false:
		speed = walk_speed

func enable() -> void:
	visible = true
	enabled = true

func disable() -> void:
	visible = false
	enabled = false
