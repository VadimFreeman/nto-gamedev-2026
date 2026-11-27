extends CharacterBody3D

# PlayerController.gd - управление игроком (WASD/мышь, взаимодействие)

class_name PlayerController

signal interacted_with(target: Node)
signal movement_state_changed(moving: bool)

@export var walk_speed: float = 4.0
@export var run_speed: float = 7.0
@export var mouse_sensitivity: float = 0.002
@export var interaction_distance: float = 2.5

var camera: Camera3D
var spring_arm: SpringArm3D
var is_running: bool = false
var target_velocity: Vector3 = Vector3.ZERO
var interaction_ray: RayCast3D

func _ready() -> void:
	# Настройка камеры
	camera = $SpringArm3D/Camera3D
	spring_arm = $SpringArm3D
	
	# Collision shape
	var collision_shape = CollisionShape3D.new()
	collision_shape.shape = BoxShape3D.new()
	collision_shape.shape.size = Vector3(0.6, 1.8, 0.6)
	add_child(collision_shape)
	
	# Raycast для взаимодействия
	interaction_ray = RayCast3D.new()
	interaction_ray.target_position = Vector3(0, 0, -interaction_distance)
	interaction_ray.collision_mask = 1
	camera.add_child(interaction_ray)
	
	# Захват мыши
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_VISIBLE
	
	if event is InputEventKey:
		if event.keycode == KEY_ESCAPE and event.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		
		if event.keycode == KEY_TAB and event.pressed:
			# Открыть магазин
			GameManager.open_shop()

func _physics_process(delta: float) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		velocity = Vector3.ZERO
		move_and_slide()
		return
	
	_handle_movement(delta)
	_handle_interaction()
	move_and_slide()

func _handle_movement(delta: float) -> void:
	var input_dir = Vector2.ZERO
	
	if Input.is_action_pressed("move_forward") or Input.is_key_pressed(KEY_W):
		input_dir.y -= 1
	if Input.is_action_pressed("move_backward") or Input.is_key_pressed(KEY_S):
		input_dir.y += 1
	if Input.is_action_pressed("move_left") or Input.is_key_pressed(KEY_A):
		input_dir.x -= 1
	if Input.is_action_pressed("move_right") or Input.is_key_pressed(KEY_D):
		input_dir.x += 1
	
	input_dir = input_dir.normalized()
	
	is_running = Input.is_action_pressed("run") or Input.is_key_pressed(KEY_SHIFT)
	var current_speed = run_speed if is_running else walk_speed
	
	if input_dir != Vector2.ZERO:
		# Движение относительно камеры
		var camera_forward = -camera.global_transform.basis.z
		camera_forward.y = 0
		camera_forward = camera_forward.normalized()
		
		var camera_right = camera.global_transform.basis.x
		camera_right.y = 0
		camera_right = camera_right.normalized()
		
		target_velocity = (camera_forward * input_dir.y + camera_right * input_dir.x) * current_speed
		target_velocity.y = velocity.y
	else:
		target_velocity = Vector3(0, velocity.y, 0)
	
	velocity = target_velocity
	movement_state_changed.emit(input_dir != Vector2.ZERO)

func _handle_interaction() -> void:
	if Input.is_action_just_pressed("interact") or (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
		# Raycast для взаимодействия
		interaction_ray.force_raycast_update()
		if interaction_ray.is_colliding():
			var collider = interaction_ray.get_collider()
			if collider and collider.has_method("on_player_interact"):
				collider.on_player_interact()
				interacted_with.emit(collider)
			elif collider and collider.get_parent() and collider.get_parent().has_method("on_player_interact"):
				collider.get_parent().on_player_interact()
				interacted_with.emit(collider.get_parent())

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# Вращение камеры
		rotate_y(-event.relative.x * mouse_sensitivity)
		spring_arm.rotate_x(-event.relative.y * mouse_sensitivity)
		# Ограничение вертикального вращения
		var rot_x = spring_arm.rotation.x
		rot_x = clamp(rot_x, -PI/2.5, PI/4)
		spring_arm.rotation.x = rot_x