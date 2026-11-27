extends Node

# CustomerManager.gd - управляет посетителями кафе
# Спавнит клиентов, управляет их очередями и уходом

class_name CustomerManager

signal customer_spawned(customer: Node)
signal customer_left(customer: Node, served: bool)
signal order_ready(customer: Node, order_type: String)
signal rush_event_started
signal rush_event_ended

enum CustomerType { REGULAR, TEA_LOVER, COFFEE_LOVER, RUSH_TEA }
enum CustomerState { WAITING, ORDERING, BEING_SERVED, LEAVING, GONE }

@export var max_customers: int = 3
@export var base_spawn_interval: float = 15.0 # seconds
@export var min_spawn_interval: float = 8.0
@export var customer_patience: float = 30.0 # seconds before leaving
@export var rush_spawn_interval: float = 5.0
@export var rush_duration: float = 60.0 # seconds

var active_customers: Array[Node] = []
var spawn_timer: float = 0.0
var current_spawn_interval: float = 15.0
var is_rush_active: bool = false
var rush_timer: float = 0.0
var spawn_positions: Array[Vector3] = []
var customer_scene: PackedScene
var next_customer_id: int = 0

@onready var spawn_points: Node3D = $SpawnPoints

func _ready() -> void:
	# Загружаем сцену клиента
	customer_scene = load("res://Scenes/Customer.tscn")
	if not customer_scene:
		# Создаем базовую сцену программно если нет файла
		_create_default_customer_scene()
	
	# Собираем позиции спавна
	if spawn_points:
		for child in spawn_points.get_children():
			if child is Marker3D:
				spawn_positions.append(child.global_position)
	
	if spawn_positions.is_empty():
		# Дефолтные позиции
		spawn_positions = [
			Vector3(-3, 0, 2),
			Vector3(0, 0, 3),
			Vector3(3, 0, 2)
		]
	
	# Слушаем rush event от GameManager
	GameManager.rush_event.connect(_on_rush_event)
	
	# Первый клиент через 5 секунд
	spawn_timer = 5.0
	current_spawn_interval = base_spawn_interval

func _process(delta: float) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	
	# Обновляем таймер спавна
	spawn_timer -= delta
	if spawn_timer <= 0.0 and active_customers.size() < max_customers:
		_spawn_customer()
		spawn_timer = current_spawn_interval
	
	# Rush event timer
	if is_rush_active:
		rush_timer -= delta
		if rush_timer <= 0.0:
			_end_rush_event()
	
	# Проверяем терпение клиентов
	_check_customer_patience(delta)

func _spawn_customer() -> void:
	if active_customers.size() >= max_customers:
		return
	
	var customer = customer_scene.instantiate()
	if not customer:
		return
	
	next_customer_id += 1
	customer.name = "Customer_%d" % next_customer_id
	
	# Определяем тип клиента
	var customer_type: CustomerType
	if is_rush_active:
		# Во время rush 80% заказывают чай
		customer_type = CustomerType.RUSH_TEA if randf() < 0.8 else CustomerType.REGULAR
	else:
		var r = randf()
		if r < 0.4:
			customer_type = CustomerType.TEA_LOVER
		elif r < 0.7:
			customer_type = CustomerType.COFFEE_LOVER
		else:
			customer_type = CustomerType.REGULAR
	
	# Находим свободную позицию
	var spawn_pos = _get_free_spawn_position()
	if spawn_pos == Vector3.ZERO and active_customers.size() >= max_customers:
		customer.queue_free()
		return

	# Добавляем в дерево перед установкой позиции
	get_tree().root.get_node("Cafe").add_child(customer)
	customer.global_position = spawn_pos
	customer.call("initialize", customer_type, spawn_pos)

	# Подключаем сигналы клиента
	customer.order_ready.connect(_on_customer_order_ready)
	customer.customer_left.connect(_on_customer_left)

	active_customers.append(customer)
	customer_spawned.emit(customer)

func _get_free_spawn_position() -> Vector3:
	# Просто возвращаем случайную позицию
	if spawn_positions.is_empty():
		return Vector3.ZERO
	return spawn_positions[randi() % spawn_positions.size()]

func _check_customer_patience(delta: float) -> void:
	for customer in active_customers:
		if customer.has_method("update_patience"):
			customer.update_patience(delta)

func _on_customer_order_ready(customer: Node, order_type: String) -> void:
	order_ready.emit(customer, order_type)

func _on_customer_left(customer: Node, served: bool) -> void:
	if customer in active_customers:
		active_customers.erase(customer)
	customer_left.emit(customer, served)

func _on_rush_event() -> void:
	if is_rush_active:
		return
	is_rush_active = true
	rush_timer = rush_duration
	current_spawn_interval = rush_spawn_interval
	max_customers = 5 # Увеличиваем лимит во время rush
	rush_event_started.emit()

func _end_rush_event() -> void:
	is_rush_active = false
	rush_timer = 0.0
	current_spawn_interval = base_spawn_interval
	max_customers = 3
	rush_event_ended.emit()

func get_active_customers() -> Array[Node]:
	return active_customers.duplicate()

func get_waiting_customers() -> Array[Node]:
	var waiting = []
	for customer in active_customers:
		if customer.has_method("get_state") and customer.get_state() == 0: # WAITING
			waiting.append(customer)
	return waiting

func force_spawn_customer(customer_type: CustomerType = CustomerType.REGULAR) -> void:
	if active_customers.size() < max_customers:
		_spawn_customer()

func _create_default_customer_scene() -> void:
	# Создаем простую сцену клиента кодом
	customer_scene = PackedScene.new()
	# Будет создано при первом спавне через код