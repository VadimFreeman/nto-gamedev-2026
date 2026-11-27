extends Control

# HUD.gd - игровой интерфейс

@onready var money_label: Label = $TopBar/MoneyContainer/MoneyLabel
@onready var day_label: Label = $TopBar/DayContainer/DayLabel
@onready var cat_mood_label: Label = $TopBar/CatMoodContainer/CatMoodLabel
@onready var coffee_label: Label = $StockBar/CoffeeStock/CoffeeLabel
@onready var tea_label: Label = $StockBar/TeaStock/TeaLabel
@onready var cat_food_label: Label = $StockBar/CatFoodStock/CatFoodLabel
@onready var prep_progress: VBoxContainer = $PrepProgress
@onready var prep_progress_bar: ProgressBar = $PrepProgress/PrepProgressBar
@onready var prep_timer_label: Label = $PrepProgress/PrepTimer
@onready var prep_label: Label = $PrepProgress/PrepLabel
@onready var drink_ready_indicator: HBoxContainer = $DrinkReadyIndicator
@onready var ready_icon: TextureRect = $DrinkReadyIndicator/ReadyIcon
@onready var ready_label: Label = $DrinkReadyIndicator/ReadyLabel
@onready var rush_indicator: HBoxContainer = $RushIndicator
@onready var rush_label: Label = $RushIndicator/RushLabel
@onready var notifications: VBoxContainer = $Notifications

func _ready() -> void:
	# Подключаем сигналы GameManager (автозагрузки)
	GameManager.money_changed.connect(_on_money_changed)
	GameManager.cat_mood_changed.connect(_on_cat_mood_changed)
	GameManager.day_changed.connect(_on_day_changed)
	GameManager.game_started.connect(_on_game_started)
	
	# Инициализация
	_update_all()
	prep_progress.hide()
	drink_ready_indicator.hide()
	rush_indicator.hide()

func _update_all() -> void:
	_on_money_changed(GameManager.money)
	_on_cat_mood_changed(GameManager.cat_mood)
	_on_day_changed(GameManager.current_day)
	_update_stock()

func _on_money_changed(amount: int) -> void:
	money_label.text = str(amount)

func _on_cat_mood_changed(mood: int) -> void:
	cat_mood_label.text = "Настроение Пончика: %d" % mood
	if mood >= 70:
		cat_mood_label.add_theme_color_override("font_color", Color.GREEN)
	elif mood >= 40:
		cat_mood_label.add_theme_color_override("font_color", Color.YELLOW)
	else:
		cat_mood_label.add_theme_color_override("font_color", Color.RED)

func _on_day_changed(day: int) -> void:
	day_label.text = "День %d" % day

func _update_stock() -> void:
	coffee_label.text = "Кофе: %d" % GameManager.coffee_stock
	tea_label.text = "Чай: %d" % GameManager.tea_stock
	cat_food_label.text = "Корм для кота: %d" % GameManager.cat_food_stock
	
	# Подсветка низких запасов
	if GameManager.coffee_stock <= 1:
		coffee_label.add_theme_color_override("font_color", Color.RED)
	else:
		coffee_label.add_theme_color_override("font_color", Color(0.8, 0.5, 0.2, 1))
	
	if GameManager.tea_stock <= 1:
		tea_label.add_theme_color_override("font_color", Color.RED)
	else:
		tea_label.add_theme_color_override("font_color", Color(0.2, 0.7, 0.2, 1))

func _on_game_started() -> void:
	# Показываем туториал при первой игре
	if not _tutorial_seen():
		await get_tree().create_timer(0.5).timeout
		_show_tutorial()
		_set_tutorial_seen()

func _tutorial_seen() -> bool:
	var file = FileAccess.open("user://tutorial_seen", FileAccess.READ)
	if file:
		file.close()
		return true
	return false

func _set_tutorial_seen() -> void:
	var file = FileAccess.open("user://tutorial_seen", FileAccess.WRITE)
	if file:
		file.store_string("1")
		file.close()

func _show_tutorial() -> void:
	var tutorial = get_parent().get_node("Tutorial")
	if tutorial:
		tutorial.popup_centered()

func _on_drink_preparing(drink_type: String, prep_time: float) -> void:
	prep_progress.show()
	prep_progress_bar.max_value = prep_time
	prep_progress_bar.value = prep_time
	prep_label.text = "Приготовление %s..." % ("кофе" if drink_type == "coffee" else "чая")
	drink_ready_indicator.hide()
	
	# Таймер обновления прогресс-бара
	var tween = create_tween()
	tween.tween_method(Callable(self, "_update_prep_progress").bind(prep_time), prep_time, 0.0, prep_time)
	tween.tween_callback(Callable(self, "_on_prep_finished"))

func _update_prep_progress(prep_time: float, value: float) -> void:
	prep_progress_bar.value = value
	prep_timer_label.text = "%.1fс" % value

func _on_prep_finished() -> void:
	# Ждем сигнал drink_ready
	pass

func _on_drink_ready(drink_type: String) -> void:
	prep_progress.hide()
	drink_ready_indicator.show()
	ready_icon.texture = _get_drink_icon(drink_type)
	ready_label.text = "%s готов! Нажмите ЛКМ на клиента" % ("Кофе" if drink_type == "coffee" else "Чай")

func _on_drink_served(customer: Node, correct: bool, tip: int) -> void:
	drink_ready_indicator.hide()
	var price = 8 if customer.get_order_type() == "coffee" else 6
	var result_text = "✓ Правильно!" if correct else "✗ Ошибка заказа"
	_show_notification("+%d₽ %s (Чаевые: %d)" % [price, result_text, tip], correct)

func _on_ingredient_shortage(ingredient: String) -> void:
	_show_notification("❌ Нет %s! Купите в магазине (Tab)" % ("кофе" if ingredient == "coffee" else "чая"), false)

func _on_rush_started() -> void:
	rush_indicator.show()
	rush_label.text = "🌊 НАПЛЫВ ПОСЕТИТЕЛЕЙ! В основном заказывают ЧАЙ! 🌊"
	_show_notification("🌊 НАПЛЫВ! Приготовьте чай заранее!", false)

func _on_rush_ended() -> void:
	rush_indicator.hide()
	_show_notification("Наплыв закончился", true)

func _get_drink_icon(drink_type: String) -> Texture2D:
	var img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	if drink_type == "coffee":
		img.fill(Color(0.4, 0.2, 0.1))
	else:
		img.fill(Color(0.2, 0.6, 0.2))
	return ImageTexture.create_from_image(img)

func _show_notification(text: String, positive: bool) -> void:
	var label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.custom_minimum_size = Vector2(350, 30)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color.GREEN if positive else Color.RED)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 1)
	
	notifications.add_child(label)
	
	# Анимация появления и исчезновения
	var tween = create_tween()
	tween.tween_property(label, "modulate:a", 1.0, 0.2)
	tween.tween_property(label, "position:y", -30, 3.0)
	tween.tween_property(label, "modulate:a", 0.0, 0.5).set_delay(2.5)
	tween.tween_callback(label.queue_free.callable())