extends Node3D

# CatController.gd - управляет котом Пончиком
# Состояния: idle, happy, sleeping, hungry, sad
# Взаимодействия: погладить, покормить

class_name CatController

signal mood_changed(mood: int)
signal state_changed(state: String)
signal interaction_finished(success: bool, message: String)

enum CatState { IDLE, HAPPY, SLEEPING, HUNGRY, SAD, BEING_PET, EATING }

@export var mood_decay_rate: float = 5.0 # per minute
@export var max_mood: int = 100
@export var min_mood: int = 0

var current_state: CatState = CatState.IDLE
var current_mood: int = 70
var target_mood: int = 70
var mood_lerp_speed: float = 2.0
var time_since_last_interaction: float = 0.0
var is_sleeping: bool = false
var sleep_recovery_rate: float = 10.0 # mood per minute when sleeping

# Node references
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var mood_label: Label3D = $MoodLabel
@onready var interaction_area: Area3D = $InteractionArea
@onready var cat_mesh: MeshInstance3D = $MeshInstance3D

func _ready() -> void:
	# Подключаем сигналы
	GameManager.cat_mood_changed.connect(_on_mood_changed)
	
	# Настройка области взаимодействия
	interaction_area.input_event.connect(_on_interaction_input)
	interaction_area.mouse_entered.connect(_on_mouse_entered)
	interaction_area.mouse_exited.connect(_on_mouse_exited)
	
	# Collision shape для области взаимодействия
	var collision_shape = CollisionShape3D.new()
	collision_shape.shape = SphereShape3D.new()
	collision_shape.shape.radius = 2.0
	interaction_area.add_child(collision_shape)
	
	# Label3D не поддерживает theme overrides как Label (2D), оставляем без стилизации
	pass
	
	# Инициализация настроения
	current_mood = GameManager.cat_mood
	target_mood = current_mood
	_update_mood_label()
	_set_state(CatState.IDLE)
	
	# Запускаем анимацию ожидания
	if animation_player and animation_player.has_animation("idle"):
		animation_player.play("idle")

func _process(delta: float) -> void:
	# Плавное изменение настроения для визуала
	if current_mood != target_mood:
		current_mood = int(lerp(current_mood, target_mood, mood_lerp_speed * delta))
		_update_mood_label()
	
	# Естественное снижение настроения
	if GameManager.current_state == GameManager.GameState.PLAYING:
		time_since_last_interaction += delta
		
		if is_sleeping and GameManager.cat_bed_purchased:
			# Восстановление настроения во сне на лежанке
			target_mood = min(max_mood, target_mood + sleep_recovery_rate * delta / 60.0)
		else:
			# Обычное снижение настроения
			var decay = mood_decay_rate * delta / 60.0
			target_mood = max(min_mood, target_mood - decay)
		
		# Обновляем состояние на основе настроения
		_update_state_from_mood()
		
		# Синхронизируем с GameManager
		if abs(GameManager.cat_mood - target_mood) > 1:
			GameManager.cat_mood = target_mood

func _on_mood_changed(new_mood: int) -> void:
	target_mood = clamp(new_mood, min_mood, max_mood)
	mood_changed.emit(target_mood)

func _update_state_from_mood() -> void:
	var new_state: CatState
	if is_sleeping:
		new_state = CatState.SLEEPING
	elif target_mood >= 80:
		new_state = CatState.HAPPY
	elif target_mood >= 50:
		new_state = CatState.IDLE
	elif target_mood >= 25:
		new_state = CatState.HUNGRY
	else:
		new_state = CatState.SAD
	
	if new_state != current_state and not is_sleeping:
		_set_state(new_state)

func _play_anim(name: String) -> void:
		if animation_player and animation_player.has_animation(name):
			animation_player.play(name)

func _set_state(new_state: CatState) -> void:
	current_state = new_state
	state_changed.emit(_state_to_string(new_state))
	
	# Запускаем соответствующую анимацию
	_play_anim("idle")
	
	match new_state:
		CatState.IDLE:
			_play_anim("idle")
		CatState.HAPPY:
			_play_anim("happy")
		CatState.SLEEPING:
			_play_anim("sleep")
		CatState.HUNGRY:
			_play_anim("hungry")
		CatState.SAD:
			_play_anim("sad")
		CatState.BEING_PET:
			_play_anim("pet")
		CatState.EATING:
			_play_anim("eat")

func _on_interaction_input(camera: Camera3D, event: InputEvent, position: Vector3, normal: Vector3, shape_idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_show_interaction_menu()

func _on_mouse_entered() -> void:
	# Подсветка или подсказка
	if cat_mesh:
		cat_mesh.material_override = _get_highlight_material()

func _on_mouse_exited() -> void:
	if cat_mesh:
		cat_mesh.material_override = _get_original_material()

func _show_interaction_menu() -> void:
	# Создаем простое меню взаимодействия
	var menu = _create_interaction_menu()
	get_tree().root.add_child(menu)
	menu.popup_centered()

func _create_interaction_menu() -> PopupPanel:
	var panel = PopupPanel.new()
	panel.size = Vector2(200, 180)
	
	var vbox = VBoxContainer.new()
	panel.add_child(vbox)
	
	var title = Label.new()
	title.text = "Пончик (Настроение: %d)" % current_mood
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	
	# Кнопка погладить
	var pet_btn = Button.new()
	pet_btn.text = "Погладить (+15 настроения)"
	pet_btn.disabled = current_mood >= max_mood
	pet_btn.pressed.connect(_on_pet_pressed.bind(panel))
	vbox.add_child(pet_btn)
	
	# Кнопка покормить
	var feed_btn = Button.new()
	feed_btn.text = "Покормить (+25 настроения, -1 корм)"
	feed_btn.disabled = GameManager.cat_food_stock <= 0 or current_mood >= max_mood
	feed_btn.pressed.connect(_on_feed_pressed.bind(panel))
	vbox.add_child(feed_btn)
	
	# Кнопка уложить спать (если есть лежанка)
	if GameManager.cat_bed_purchased and not is_sleeping:
		var sleep_btn = Button.new()
		sleep_btn.text = "Уложить спать"
		sleep_btn.pressed.connect(_on_sleep_pressed.bind(panel))
		vbox.add_child(sleep_btn)
	
	# Кнопка закрыть
	var close_btn = Button.new()
	close_btn.text = "Закрыть"
	close_btn.pressed.connect(panel.hide)
	vbox.add_child(close_btn)
	
	return panel

func _on_pet_pressed(panel: PopupPanel) -> void:
	panel.hide()
	_set_state(CatState.BEING_PET)
	GameManager.pet_cat()
	time_since_last_interaction = 0.0
	
	# Возвращаем в обычное состояние через анимацию
	await get_tree().create_timer(1.5).timeout
	if current_state == CatState.BEING_PET:
		_update_state_from_mood()
	interaction_finished.emit(true, "Пончик доволен!")

func _on_feed_pressed(panel: PopupPanel) -> void:
	panel.hide()
	if GameManager.cat_food_stock > 0:
		_set_state(CatState.EATING)
		GameManager.feed_cat()
		time_since_last_interaction = 0.0
		
		await get_tree().create_timer(2.0).timeout
		if current_state == CatState.EATING:
			_update_state_from_mood()
		interaction_finished.emit(true, "Пончик наелся!")
	else:
		interaction_finished.emit(false, "Нет корма!")

func _on_sleep_pressed(panel: PopupPanel) -> void:
	panel.hide()
	is_sleeping = true
	_set_state(CatState.SLEEPING)
	interaction_finished.emit(true, "Пончик спит...")

func wake_up() -> void:
	if is_sleeping:
		is_sleeping = false
		_update_state_from_mood()
		interaction_finished.emit(true, "Пончик проснулся!")

func _update_mood_label() -> void:
	if mood_label:
		mood_label.text = "%d" % current_mood

func _get_highlight_material() -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color.YELLOW
	mat.emission_enabled = true
	mat.emission_color = Color.YELLOW * 0.3
	return mat

func _get_original_material() -> StandardMaterial3D:
	return cat_mesh.get_surface_override_material(0) if cat_mesh.get_surface_override_material(0) else StandardMaterial3D.new()

func get_mood() -> int:
	return current_mood

func get_state() -> CatState:
	return current_state

func _state_to_string(state: CatState) -> String:
	match state:
		CatState.IDLE: return "IDLE"
		CatState.HAPPY: return "HAPPY"
		CatState.SLEEPING: return "SLEEPING"
		CatState.HUNGRY: return "HUNGRY"
		CatState.SAD: return "SAD"
		CatState.BEING_PET: return "BEING_PET"
		CatState.EATING: return "EATING"
	return "UNKNOWN"