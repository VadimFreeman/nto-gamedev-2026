extends Node

# Автозагрузка: GameManager
# Управляет глобальным состоянием игры, переключением сцен, сохранением прогресса

signal game_started
signal game_ended(results: Dictionary)
signal day_changed(day: int)
signal money_changed(amount: int)
signal cat_mood_changed(mood: int)
signal rush_event

enum GameState { MENU, PLAYING, PAUSED, SHOP, TUTORIAL, RESULTS, GAME_OVER }

var current_state: GameState = GameState.MENU
var current_day: int = 1
var money: int = 25
var coffee_stock: int = 3
var tea_stock: int = 3
var cat_mood: int = 70
var cat_food_stock: int = 3
var coffee_machine_upgraded: bool = false
var cat_bed_purchased: bool = false
var total_customers_served: int = 0
var total_tips_earned: int = 0
var game_start_time: float = 0
var rush_event_triggered: bool = false

const MAX_CAT_MOOD = 100
const MIN_CAT_MOOD = 0
const CAT_MOOD_DECAY_PER_MINUTE = 5
const RUSH_EVENT_TIME = 300.0 # 5 minutes in seconds

func _ready() -> void:
	game_start_time = Time.get_ticks_msec() / 1000.0
	_save_game()

func _process(delta: float) -> void:
	if current_state != GameState.PLAYING:
		return
	
	# Cat mood decay
	var elapsed_minutes = (Time.get_ticks_msec() / 1000.0 - game_start_time) / 60.0
	var mood_loss = int(elapsed_minutes * CAT_MOOD_DECAY_PER_MINUTE)
	if cat_bed_purchased:
		mood_loss = int(mood_loss * 0.5) # Bed slows decay
	
	# Check rush event
	if not rush_event_triggered and (Time.get_ticks_msec() / 1000.0 - game_start_time) >= RUSH_EVENT_TIME:
		rush_event_triggered = true
		_rush_event()
	
	_update_cat_mood_display()

func start_new_game() -> void:
	current_day = 1
	money = 25
	coffee_stock = 3
	tea_stock = 3
	cat_mood = 70
	cat_food_stock = 3
	coffee_machine_upgraded = false
	cat_bed_purchased = false
	total_customers_served = 0
	total_tips_earned = 0
	rush_event_triggered = false
	game_start_time = Time.get_ticks_msec() / 1000.0
	current_state = GameState.PLAYING
	game_started.emit()
	_save_game()

func add_money(amount: int) -> void:
	money += amount
	money_changed.emit(money)
	_save_game()

func spend_money(amount: int) -> bool:
	if money >= amount:
		money -= amount
		money_changed.emit(money)
		_save_game()
		return true
	return false

func use_coffee() -> bool:
	if coffee_stock > 0:
		coffee_stock -= 1
		_save_game()
		return true
	return false

func use_tea() -> bool:
	if tea_stock > 0:
		tea_stock -= 1
		_save_game()
		return true
	return false

func use_cat_food() -> bool:
	if cat_food_stock > 0:
		cat_food_stock -= 1
		_save_game()
		return true
	return false

func pet_cat() -> void:
	cat_mood = min(MAX_CAT_MOOD, cat_mood + 15)
	cat_mood_changed.emit(cat_mood)
	_save_game()

func feed_cat() -> void:
	if use_cat_food():
		cat_mood = min(MAX_CAT_MOOD, cat_mood + 25)
		cat_mood_changed.emit(cat_mood)

func buy_coffee_machine_upgrade() -> bool:
	if not coffee_machine_upgraded and spend_money(15):
		coffee_machine_upgraded = true
		_save_game()
		return true
	return false

func buy_cat_bed() -> bool:
	if not cat_bed_purchased and spend_money(12):
		cat_bed_purchased = true
		_save_game()
		return true
	return false

func register_customer_served(tip: int) -> void:
	total_customers_served += 1
	total_tips_earned += tip
	_save_game()

func get_coffee_prep_time() -> float:
	return 3.0 if coffee_machine_upgraded else 5.0

func get_cat_mood_multiplier() -> float:
	# Mood affects tips: 0-100 maps to 0.5-1.5 multiplier
	return 0.5 + (cat_mood / 100.0)

func _rush_event() -> void:
	rush_event.emit()

func _update_cat_mood_display() -> void:
	# Called periodically to update UI
	pass

func end_game() -> void:
	var play_time = Time.get_ticks_msec() / 1000.0 - game_start_time
	var results = {
		"days_survived": current_day,
		"total_money": money,
		"customers_served": total_customers_served,
		"total_tips": total_tips_earned,
		"final_cat_mood": cat_mood,
		"play_time_seconds": play_time,
		"coffee_machine_upgraded": coffee_machine_upgraded,
		"cat_bed_purchased": cat_bed_purchased
	}
	current_state = GameState.RESULTS
	game_ended.emit(results)

func pause_game() -> void:
	if current_state == GameState.PLAYING:
		current_state = GameState.PAUSED
		get_tree().paused = true

func resume_game() -> void:
	if current_state == GameState.PAUSED:
		current_state = GameState.PLAYING
		get_tree().paused = false

func open_shop() -> void:
	if current_state == GameState.PLAYING:
		current_state = GameState.SHOP
		get_tree().paused = true

func close_shop() -> void:
	if current_state == GameState.SHOP:
		current_state = GameState.PLAYING
		get_tree().paused = false

func _save_game() -> void:
	var save_data = {
		"current_day": current_day,
		"money": money,
		"coffee_stock": coffee_stock,
		"tea_stock": tea_stock,
		"cat_mood": cat_mood,
		"cat_food_stock": cat_food_stock,
		"coffee_machine_upgraded": coffee_machine_upgraded,
		"cat_bed_purchased": cat_bed_purchased,
		"total_customers_served": total_customers_served,
		"total_tips_earned": total_tips_earned,
		"game_start_time": game_start_time,
		"rush_event_triggered": rush_event_triggered
	}
	var file = FileAccess.open("user://save_game.json", FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(save_data))
		file.close()

func load_game() -> bool:
	var file = FileAccess.open("user://save_game.json", FileAccess.READ)
	if not file:
		return false
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	if data:
		current_day = data.current_day
		money = data.money
		coffee_stock = data.coffee_stock
		tea_stock = data.tea_stock
		cat_mood = data.cat_mood
		cat_food_stock = data.cat_food_stock
		coffee_machine_upgraded = data.coffee_machine_upgraded
		cat_bed_purchased = data.cat_bed_purchased
		total_customers_served = data.total_customers_served
		total_tips_earned = data.total_tips_earned
		game_start_time = data.game_start_time
		rush_event_triggered = data.rush_event_triggered
		return true
	return false

func get_state_dict() -> Dictionary:
	return {
		"money": money,
		"coffee_stock": coffee_stock,
		"tea_stock": tea_stock,
		"cat_mood": cat_mood,
		"cat_food_stock": cat_food_stock,
		"coffee_machine_upgraded": coffee_machine_upgraded,
		"cat_bed_purchased": cat_bed_purchased,
		"current_day": current_day,
		"rush_active": rush_event_triggered
	}