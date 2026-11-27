extends Node

# Автозагрузка: Economy
# Управляет магазином, ценами и покупками

signal item_purchased(item_id: String)
signal purchase_failed(reason: String)
signal stock_changed(item_id: String, new_amount: int)

var shop_items: Dictionary = {
	"coffee_beans": {
		"name": "Кофейные зёрна (x3)",
		"description": "Пополняет запас кофе на 3 порции",
		"price": 8,
		"stock": 999,
		"max_stock": 999,
		"type": "consumable",
		"effect": {"coffee": 3}
	},
	"tea_leaves": {
		"name": "Чайные листья (x3)",
		"description": "Пополняет запас чая на 3 порции",
		"price": 6,
		"stock": 999,
		"max_stock": 999,
		"type": "consumable",
		"effect": {"tea": 3}
	},
	"cat_food": {
		"name": "Корм для кота (x1)",
		"description": "Корм для Пончика, повышает настроение на 25",
		"price": 5,
		"stock": 999,
		"max_stock": 999,
		"type": "consumable",
		"effect": {"cat_food": 1}
	},
	"coffee_machine_upgrade": {
		"name": "Улучшение кофемашины",
		"description": "Сокращает приготовление кофе с 5 до 3 секунд",
		"price": 15,
		"stock": 1,
		"max_stock": 1,
		"type": "permanent",
		"effect": {"coffee_machine_upgraded": true},
		"one_time": true
	},
	"cat_bed": {
		"name": "Лежанка для Пончика",
		"description": "Медленно восстанавливает настроение кота",
		"price": 12,
		"stock": 1,
		"max_stock": 1,
		"type": "permanent",
		"effect": {"cat_bed_purchased": true},
		"one_time": true
	}
}

func get_shop_items() -> Array[Dictionary]:
	var items = []
	for key in shop_items:
		var item = shop_items[key].duplicate(true)
		item.id = key
		item.can_afford = GameManager.money >= item.price
		item.owned = _is_owned(key)
		items.append(item)
	return items

func _is_owned(item_id: String) -> bool:
	match item_id:
		"coffee_machine_upgrade":
			return GameManager.coffee_machine_upgraded
		"cat_bed":
			return GameManager.cat_bed_purchased
		_:
			return false

func purchase_item(item_id: String) -> bool:
	if not shop_items.has(item_id):
		purchase_failed.emit("Предмет не найден")
		return false
	
	var item = shop_items[item_id]
	
	if item.one_time and _is_owned(item_id):
		purchase_failed.emit("Уже куплено")
		return false
	
	if GameManager.money < item.price:
		purchase_failed.emit("Недостаточно денег")
		return false
	
	if item.stock <= 0:
		purchase_failed.emit("Нет в наличии")
		return false
	
	# Process purchase
	if not GameManager.spend_money(item.price):
		purchase_failed.emit("Ошибка оплаты")
		return false
	
	# Apply effects
	for effect_key in item.effect:
		match effect_key:
			"coffee":
				GameManager.coffee_stock += item.effect[effect_key]
				stock_changed.emit("coffee", GameManager.coffee_stock)
			"tea":
				GameManager.tea_stock += item.effect[effect_key]
				stock_changed.emit("tea", GameManager.tea_stock)
			"cat_food":
				GameManager.cat_food_stock += item.effect[effect_key]
				stock_changed.emit("cat_food", GameManager.cat_food_stock)
			"coffee_machine_upgraded":
				GameManager.coffee_machine_upgraded = true
			"cat_bed_purchased":
				GameManager.cat_bed_purchased = true
	
	if item.one_time:
		item.stock = 0
	
	item_purchased.emit(item_id)
	return true

func get_item_price(item_id: String) -> int:
	return shop_items[item_id].price if shop_items.has(item_id) else 0

func can_afford(item_id: String) -> bool:
	return GameManager.money >= get_item_price(item_id)

func get_coffee_price() -> int:
	return 8

func get_tea_price() -> int:
	return 6

func calculate_tip(base_tip: int, cat_mood: int) -> int:
	var multiplier = 0.5 + (cat_mood / 100.0) # 0.5 to 1.5
	return int(base_tip * multiplier)