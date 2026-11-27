extends Node

# OrderManager.gd - управление приготовлением и выдачей заказов

class_name OrderManager

signal drink_preparing(drink_type: String, prep_time: float)
signal drink_ready(drink_type: String)
signal drink_served(customer: Node, correct: bool, tip: int)
signal ingredient_shortage(ingredient: String)

enum DrinkType { COFFEE, TEA }

var current_drink: DrinkType = DrinkType.COFFEE
var is_preparing: bool = false
var prep_timer: float = 0.0
var prepared_drink: DrinkType = DrinkType.COFFEE
var has_prepared_drink: bool = false
var current_customer: Node = null

const COFFEE_PRICE = 8
const TEA_PRICE = 6
const BASE_TIP_MIN = 0
const BASE_TIP_MAX = 4

func _ready() -> void:
	GameManager.money_changed.connect(_on_money_changed)

func _process(delta: float) -> void:
	if is_preparing:
		prep_timer -= delta
		if prep_timer <= 0.0:
			_finish_preparing()

func start_preparing(drink_type: String, customer: Node) -> bool:
	if is_preparing:
		return false # Уже готовим
	
	if has_prepared_drink:
		return false # Уже есть готовый напиток
	
	# Проверяем ингредиенты
	if drink_type == "coffee":
		if not GameManager.use_coffee():
			ingredient_shortage.emit("coffee")
			return false
		current_drink = DrinkType.COFFEE
		prep_timer = GameManager.get_coffee_prep_time()
	elif drink_type == "tea":
		if not GameManager.use_tea():
			ingredient_shortage.emit("tea")
			return false
		current_drink = DrinkType.TEA
		prep_timer = 5.0 # Чай всегда 5 сек
	else:
		return false
	
	current_customer = customer
	is_preparing = true
	drink_preparing.emit(drink_type, prep_timer)
	return true

func _finish_preparing() -> void:
	is_preparing = false
	has_prepared_drink = true
	prepared_drink = current_drink
	drink_ready.emit("coffee" if current_drink == DrinkType.COFFEE else "tea")

func serve_to_customer(customer: Node) -> bool:
	if not has_prepared_drink or customer != current_customer:
		return false
	
	var drink_str = "coffee" if prepared_drink == DrinkType.COFFEE else "tea"
	var correct = customer.serve_drink(drink_str)
	
	# Расчет оплаты и чаевых
	var base_price = COFFEE_PRICE if prepared_drink == DrinkType.COFFEE else TEA_PRICE
	var base_tip = randi_range(BASE_TIP_MIN, BASE_TIP_MAX)
	var final_tip = Economy.calculate_tip(base_tip, GameManager.cat_mood)
	
	var total_earned = base_price
	if correct:
		total_earned += final_tip
	
	GameManager.add_money(total_earned)
	GameManager.register_customer_served(final_tip)
	
	drink_served.emit(customer, correct, final_tip)
	
	# Сброс
	has_prepared_drink = false
	prepared_drink = DrinkType.COFFEE
	current_customer = null
	
	return true

func cancel_preparing() -> void:
	if is_preparing:
		# Возвращаем ингредиенты
		if current_drink == DrinkType.COFFEE:
			GameManager.coffee_stock += 1
		else:
			GameManager.tea_stock += 1
		is_preparing = false
		prep_timer = 0.0
		current_customer = null

func get_prep_progress() -> float:
	if not is_preparing:
		return 0.0
	var total_time = GameManager.get_coffee_prep_time() if current_drink == DrinkType.COFFEE else 5.0
	return 1.0 - (prep_timer / total_time)

func get_current_drink_type() -> String:
	if current_drink == DrinkType.COFFEE:
		return "coffee"
	return "tea"

func has_drink_ready() -> bool:
	return has_prepared_drink

func _on_money_changed(amount: int) -> void:
	pass # UI обновится само