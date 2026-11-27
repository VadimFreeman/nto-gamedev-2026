extends Node3D

# Cafe.gd - основной скрипт сцены кафе, связывает все системы

@onready var player: PlayerController = $Player
@onready var cat: CatController = $Cat
@onready var customer_manager: CustomerManager = $CustomerManager
@onready var order_manager: OrderManager = $OrderManager
@onready var hud_node: Node = $HUD
@onready var shop_node: Node = $Shop
@onready var tutorial_node: Node = $Tutorial
@onready var results_node: Node = $Results
@onready var pause_menu_node: Node = $PauseMenu

func _ready() -> void:
	# UI скрипты не прикрепляются через set_script (конфликт типов с кэшированными .tscn)
	# Логика UI обрабатывается напрямую в Cafe.gd
	
	# Подключаем сигналы GameManager
	GameManager.game_started.connect(_on_game_started)
	GameManager.game_ended.connect(_on_game_ended)
	
	# Подключаем сигналы OrderManager
	order_manager.drink_preparing.connect(_on_drink_preparing)
	order_manager.drink_ready.connect(_on_drink_ready)
	order_manager.drink_served.connect(_on_drink_served)
	
	# Подключаем сигналы CustomerManager
	customer_manager.order_ready.connect(_on_customer_order_ready)
	customer_manager.customer_left.connect(_on_customer_left)
	
	# Подключаем кнопки (с проверкой на существование)
	_connect_pause_buttons()
	_connect_results_buttons()
	_connect_tutorial_buttons()
	_connect_shop_buttons()
	
	# Проверяем загрузку сохранения
	if GameManager.load_game():
		GameManager.current_state = GameManager.GameState.PLAYING
		GameManager.game_started.emit()
	else:
		GameManager.start_new_game()

func _connect_pause_buttons() -> void:
	var vb = pause_menu_node.get_node_or_null("Panel/VBoxContainer")
	if vb:
		if vb.has_node("ResumeButton"):
			vb.get_node("ResumeButton").pressed.connect(_on_resume)
		if vb.has_node("ShopButton"):
			vb.get_node("ShopButton").pressed.connect(_on_open_shop)
		if vb.has_node("TutorialButton"):
			vb.get_node("TutorialButton").pressed.connect(_on_open_tutorial)
		if vb.has_node("RestartButton"):
			vb.get_node("RestartButton").pressed.connect(_on_restart)
		if vb.has_node("MenuButton"):
			vb.get_node("MenuButton").pressed.connect(_on_main_menu)

func _connect_results_buttons() -> void:
	var vb = results_node.get_node_or_null("Panel/VBoxContainer/ButtonsContainer")
	if vb:
		if vb.has_node("RestartButton"):
			vb.get_node("RestartButton").pressed.connect(_on_restart)
		if vb.has_node("MenuButton"):
			vb.get_node("MenuButton").pressed.connect(_on_main_menu)
		if vb.has_node("QuitButton"):
			vb.get_node("QuitButton").pressed.connect(_on_quit)

func _connect_tutorial_buttons() -> void:
	var btn = tutorial_node.get_node_or_null("Panel/VBoxContainer/CloseButton")
	if btn:
		btn.pressed.connect(_on_tutorial_done)

func _connect_shop_buttons() -> void:
	var btn = shop_node.get_node_or_null("Panel/VBoxContainer/CloseBar/CloseButton")
	if btn:
		btn.pressed.connect(_on_shop_closed)

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.keycode == KEY_ESCAPE and event.pressed:
			_on_pause_toggle()
		if event.keycode == KEY_TAB and event.pressed:
			_on_open_shop()

func _on_game_started() -> void:
	# Скрываем меню, показываем HUD
	if hud_node: hud_node.show()
	if shop_node: shop_node.hide()
	if tutorial_node: tutorial_node.hide()
	if results_node: results_node.hide()
	if pause_menu_node: pause_menu_node.hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_game_ended(results_dict: Dictionary) -> void:
	_show_results(results_dict)

func _on_pause_toggle() -> void:
	if GameManager.current_state == GameManager.GameState.PLAYING:
		GameManager.pause_game()
		pause_menu_node.popup_centered()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif GameManager.current_state == GameManager.GameState.PAUSED:
		_on_resume()

func _on_resume() -> void:
	pause_menu_node.hide()
	GameManager.resume_game()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_open_shop() -> void:
	if GameManager.current_state == GameManager.GameState.PLAYING:
		GameManager.open_shop()
		shop_node.show_shop()
	elif GameManager.current_state == GameManager.GameState.PAUSED:
		pause_menu_node.hide()
		GameManager.resume_game()
		GameManager.open_shop()
		shop_node.show_shop()

func _on_shop_closed() -> void:
	if GameManager.current_state == GameManager.GameState.SHOP:
		shop_node.hide()
		GameManager.close_shop()

func _on_open_tutorial() -> void:
	if GameManager.current_state == GameManager.GameState.PLAYING:
		GameManager.pause_game()
		tutorial_node.show()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif GameManager.current_state == GameManager.GameState.PAUSED:
		pause_menu_node.hide()
		tutorial_node.show()

func _on_tutorial_done() -> void:
	tutorial_node.hide()
	if GameManager.current_state == GameManager.GameState.PAUSED:
		GameManager.resume_game()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_drink_preparing(drink_type: String, prep_time: float) -> void:
	# Сигнал передается в HUD
	pass

func _on_drink_ready(drink_type: String) -> void:
	pass

func _on_drink_served(customer: Node, correct: bool, tip: int) -> void:
	pass

func _on_customer_order_ready(customer: Node, order_type: String) -> void:
	# Игрок взял заказ, начинаем приготовление
	var success = order_manager.start_preparing(order_type, customer)
	if not success:
		# Не удалось начать приготовление (нет ингредиентов или уже готовим)
		pass

func _on_customer_left(customer: Node, served: bool) -> void:
	if not served:
		# Клиент ушел недовольный
		_show_notification("Посетитель ушел недовольный 😞", false)

func _show_results(results_dict: Dictionary) -> void:
	if hud_node: hud_node.hide()
	if shop_node: shop_node.hide()
	if tutorial_node: tutorial_node.hide()
	if pause_menu_node: pause_menu_node.hide()
	
	# Заполняем результаты
	var stats = results_node.get_node_or_null("Panel/VBoxContainer/StatsContainer")
	if stats:
		if stats.has_node("StatDay/StatDayValue"):
			stats.get_node("StatDay/StatDayValue").text = str(results_dict.days_survived)
		if stats.has_node("StatMoney/StatMoneyValue"):
			stats.get_node("StatMoney/StatMoneyValue").text = "%d₽" % results_dict.total_money
		if stats.has_node("StatCustomers/StatCustomersValue"):
			stats.get_node("StatCustomers/StatCustomersValue").text = str(results_dict.customers_served)
		if stats.has_node("StatTips/StatTipsValue"):
			stats.get_node("StatTips/StatTipsValue").text = "%d₽" % results_dict.total_tips
		if stats.has_node("StatCatMood/StatCatMoodValue"):
			stats.get_node("StatCatMood/StatCatMoodValue").text = str(results_dict.final_cat_mood)
	
		var minutes = int(results_dict.play_time_seconds / 60)
		var seconds = int(results_dict.play_time_seconds % 60)
		if stats.has_node("StatTime/StatTimeValue"):
			stats.get_node("StatTime/StatTimeValue").text = "%d:%02d" % [minutes, seconds]
	
		var upgrades_text = []
		if results_dict.coffee_machine_upgraded:
			upgrades_text.append("☕ Улучшение кофемашины")
		if results_dict.cat_bed_purchased:
			upgrades_text.append("🛏️ Лежанка для Пончика")
	
		if upgrades_text.is_empty():
			upgrades_text.append("—")
	
		if stats.has_node("UpgradesContainer/UpgradesValue"):
			stats.get_node("UpgradesContainer/UpgradesValue").text = ", ".join(upgrades_text)
	
	results_node.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_restart() -> void:
	if results_node: results_node.hide()
	GameManager.start_new_game()

func _on_main_menu() -> void:
	if results_node: results_node.hide()
	get_tree().change_scene_to_file("res://Scenes/MainMenu.tscn")

func _on_quit() -> void:
	get_tree().quit()

func _show_notification(text: String, positive: bool) -> void:
	if hud_node and hud_node.has_method("_show_notification"):
		hud_node._show_notification(text, positive)
