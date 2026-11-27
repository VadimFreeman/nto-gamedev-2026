extends Control

# Shop.gd - интерфейс магазина

@onready var items_container: VBoxContainer = $Panel/VBoxContainer/ItemsContainer/ItemsVBox
@onready var money_display: Label = $Panel/VBoxContainer/TitleBar/MoneyDisplay
@onready var close_btn: Button = $Panel/VBoxContainer/CloseBar/CloseButton

func _ready() -> void:
	close_btn.pressed.connect(hide_shop)
	Economy.item_purchased.connect(_on_item_purchased)
	Economy.purchase_failed.connect(_on_purchase_failed)
	Economy.stock_changed.connect(_on_stock_changed)
	GameManager.money_changed.connect(_update_money_display)
	
	# Кнопка Tab открывает/закрывает магазин
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func show_shop() -> void:
	_refresh_items()
	_update_money_display(GameManager.money)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	visible = true

func hide_shop() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().paused = false
	GameManager.close_shop()

func _refresh_items() -> void:
	# Очищаем контейнер
	for child in items_container.get_children():
		child.queue_free()
	
	var items = Economy.get_shop_items()
	for item in items:
		var item_ui = _create_item_ui(item)
		items_container.add_child(item_ui)

func _create_item_ui(item: Dictionary) -> HBoxContainer:
	var container = HBoxContainer.new()
	container.custom_minimum_size = Vector2(520, 80)
	container.theme_override_constants = {"separation": 10}
	
	# Иконка
	var icon = TextureRect.new()
	icon.custom_minimum_size = Vector2(64, 64)
	icon.texture = _get_item_icon(item.id)
	icon.expand_mode = 2 # EXPAND_MODE_KEEP_SIZE_CENTERED
	container.add_child(icon)
	
	# Информация
	var info_vbox = VBoxContainer.new()
	info_vbox.custom_minimum_size = Vector2(250, 0)
	
	var name_label = Label.new()
	name_label.text = item.name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.add_theme_font_size_override("font_size", 20)
	if item.owned:
		name_label.add_theme_color_override("font_color", Color(0.5, 1, 0.5, 1))
	info_vbox.add_child(name_label)
	
	var desc_label = Label.new()
	desc_label.text = item.description
	desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	desc_label.add_theme_font_size_override("font_size", 14)
	desc_label.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8, 1))
	info_vbox.add_child(desc_label)
	
	container.add_child(info_vbox)
	
	# Цена и кнопка
	var right_vbox = VBoxContainer.new()
	right_vbox.custom_minimum_size = Vector2(150, 0)
	right_vbox.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	
	var price_label = Label.new()
	if item.owned:
		price_label.text = "КУПЛЕНО"
		price_label.add_theme_color_override("font_color", Color(0.5, 1, 0.5, 1))
	else:
		price_label.text = "%d₽" % item.price
		price_label.add_theme_color_override("font_color", Color(1, 0.9, 0.2, 1) if item.can_afford else Color.RED)
	price_label.add_theme_font_size_override("font_size", 22)
	right_vbox.add_child(price_label)
	
	if not item.owned and not (item.one_time and item.owned):
		var buy_btn = Button.new()
		buy_btn.text = "Купить"
		buy_btn.custom_minimum_size = Vector2(120, 35)
		buy_btn.disabled = not item.can_afford
		buy_btn.pressed.connect(_on_buy_pressed.bind(item.id))
		right_vbox.add_child(buy_btn)
	
	container.add_child(right_vbox)
	
	return container

func _get_item_icon(item_id: String) -> Texture2D:
	var img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	match item_id:
		"coffee_beans":
			img.fill(Color(0.4, 0.2, 0.1))
		"tea_leaves":
			img.fill(Color(0.2, 0.6, 0.2))
		"cat_food":
			img.fill(Color(0.8, 0.5, 0.2))
		"coffee_machine_upgrade":
			img.fill(Color(0.6, 0.6, 0.7))
		"cat_bed":
			img.fill(Color(0.8, 0.6, 0.4))
		_:
			img.fill(Color(0.5, 0.5, 0.5))
	return ImageTexture.create_from_image(img)

func _on_buy_pressed(item_id: String) -> void:
	Economy.purchase_item(item_id)

func _on_item_purchased(item_id: String) -> void:
	_refresh_items()
	_update_money_display(GameManager.money)
	_show_notification("Куплено: %s" % Economy.shop_items[item_id].name)

func _on_purchase_failed(reason: String) -> void:
	_show_notification("❌ %s" % reason)

func _on_stock_changed(item_id: String, new_amount: int) -> void:
	_refresh_items()

func _update_money_display(amount: int) -> void:
	money_display.text = "💰 %d монет" % amount

func _show_notification(text: String) -> void:
	var parent_cafe = get_parent()
	if parent_cafe and parent_cafe.has_node("HUD"):
		var hud = parent_cafe.get_node("HUD")
		if hud and hud.has_method("_show_notification"):
			hud._show_notification(text, true)
