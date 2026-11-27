extends CharacterBody3D

# Customer.tscn script - отдельный посетитель кафе

class_name Customer

signal order_ready(customer: Node, order_type: String)
signal customer_left(customer: Node, served: bool)
signal mood_changed(mood: float)

enum CustomerType { REGULAR, TEA_LOVER, COFFEE_LOVER, RUSH_TEA }
enum CustomerState { WAITING, ORDERING, BEING_SERVED, DRINKING, LEAVING, GONE }

@export var walk_speed: float = 2.0
@export var max_patience: float = 30.0
@export var drink_time: float = 5.0

var customer_type: CustomerType = CustomerType.REGULAR
var current_state: CustomerState = CustomerState.WAITING
var current_patience: float = 30.0
var target_position: Vector3
var order_type: String = "coffee"
var drink_timer: float = 0.0
var interaction_area: Area3D
var bubble_ui: Control
var order_bubble: Node
var mood: float = 1.0 # 0.0 - 1.0

func initialize(type: CustomerType, spawn_pos: Vector3) -> void:
	customer_type = type
	target_position = spawn_pos
	current_patience = max_patience
	current_state = CustomerState.WAITING
	
	# Определяем заказ на основе типа
	_determine_order()
	
	# Collision shape для персонажа
	var collision_shape = CollisionShape3D.new()
	collision_shape.shape = BoxShape3D.new()
	collision_shape.shape.size = Vector3(0.6, 1.8, 0.6)
	add_child(collision_shape)
	
	# Настройка коллизии
	collision_layer = 0
	collision_mask = 0
	
	# Создаем область взаимодействия
	interaction_area = Area3D.new()
	var col_shape = CollisionShape3D.new()
	var sphere = SphereShape3D.new()
	sphere.radius = 1.5
	col_shape.shape = sphere
	interaction_area.add_child(col_shape)
	interaction_area.input_event.connect(_on_interaction_input)
	add_child(interaction_area)
	
	# Создаем UI пузырь заказа
	_create_order_bubble()
	
	# Анимация появления (через дочерний спрайт, так как у CharacterBody3D нет modulate)
	var sprite_child = get_node_or_null("OrderBubble/Sprite3D")
	if sprite_child:
		var tween = create_tween()
		tween.tween_property(sprite_child, "modulate:a", 0.0, 1.0)
		tween.tween_callback(Callable(self, "_start_waiting"))
	else:
		_start_waiting()

func _determine_order() -> void:
	match customer_type:
		CustomerType.TEA_LOVER:
			order_type = "tea" if randf() < 0.8 else "coffee"
		CustomerType.COFFEE_LOVER:
			order_type = "coffee" if randf() < 0.8 else "tea"
		CustomerType.RUSH_TEA:
			order_type = "tea"
		_:
			order_type = "coffee" if randf() < 0.6 else "tea"

func _create_order_bubble() -> void:
	bubble_ui = Control.new()
	bubble_ui.name = "OrderBubble"
	
	var sprite = Sprite3D.new()
	sprite.texture = _get_order_icon(order_type)
	sprite.scale = Vector3(0.5, 0.5, 0.5)
	sprite.position = Vector3(0, 2.5, 0)
	add_child(sprite)
	order_bubble = sprite
	
	# Изначально скрыт
	sprite.hide()

func _get_order_icon(order: String) -> Texture2D:
	# Возвращаем программно созданную текстуру или загружаем
	# Для простоты создаем простой квадрат нужного цвета
	var img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	if order == "coffee":
		img.fill(Color(0.4, 0.2, 0.1)) # Коричневый
	else:
		img.fill(Color(0.2, 0.6, 0.2)) # Зеленый
	var tex = ImageTexture.create_from_image(img)
	return tex

func _start_waiting() -> void:
	current_state = CustomerState.ORDERING
	if order_bubble:
		order_bubble.show()
	# Ждем пока игрок подойдет и возьмет заказ

func _process(delta: float) -> void:
	if current_state == CustomerState.GONE:
		return
	
	# Движение к цели
	if global_position.distance_to(target_position) > 0.1:
		var direction = (target_position - global_position).normalized()
		velocity = direction * walk_speed
		move_and_slide()
		look_at(target_position, Vector3.UP)
		rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), 0.1)
	
	# Обновление терпения
	if current_state in [CustomerState.WAITING, CustomerState.ORDERING, CustomerState.BEING_SERVED]:
		current_patience -= delta
		mood = current_patience / max_patience
		mood_changed.emit(mood)
		
		if current_patience <= 0:
			_leave_unsatisfied()
	
	# Время выпивания
	if current_state == CustomerState.DRINKING:
		drink_timer -= delta
		if drink_timer <= 0:
			_leave_satisfied()

func update_patience(delta: float) -> void:
	# Вызывается из CustomerManager
	pass # Логика в _process

func _on_interaction_input(camera: Camera3D, event: InputEvent, position: Vector3, normal: Vector3, shape_idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_customer_clicked()

func _on_customer_clicked() -> void:
	match current_state:
		CustomerState.ORDERING:
			# Игрок взял заказ
			current_state = CustomerState.BEING_SERVED
			order_bubble.hide()
			order_ready.emit(self, order_type)
		CustomerState.BEING_SERVED:
			# Игрок принес напиток - проверяем правильность в OrderManager
			pass
		_:
			pass

func serve_drink(drink_type: String) -> bool:
	if current_state != CustomerState.BEING_SERVED:
		return false
	
	var correct = (drink_type == order_type)
	current_state = CustomerState.DRINKING
	drink_timer = drink_time
	
	if correct:
		mood = 1.0
	else:
		mood = 0.3
	
	mood_changed.emit(mood)
	return correct

func _leave_satisfied() -> void:
	current_state = CustomerState.LEAVING
	_play_leave_animation(true)

func _leave_unsatisfied() -> void:
	current_state = CustomerState.LEAVING
	_play_leave_animation(false)

func _play_leave_animation(satisfied: bool) -> void:
	order_bubble.hide()
	
	var tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	tween.tween_callback(Callable(_finish_leaving.bind(satisfied)))

func _finish_leaving(satisfied: bool) -> void:
	current_state = CustomerState.GONE
	customer_left.emit(self, satisfied)
	queue_free()

func get_state() -> int:
	return int(current_state)

func get_order_type() -> String:
	return order_type

func get_mood() -> float:
	return mood