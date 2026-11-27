extends Control

# MainMenu.gd - главное меню

@onready var start_btn: Button = $CenterContainer/VBoxContainer/ButtonsVBox/StartButton
@onready var continue_btn: Button = $CenterContainer/VBoxContainer/ButtonsVBox/ContinueButton
@onready var tutorial_btn: Button = $CenterContainer/VBoxContainer/ButtonsVBox/TutorialButton
@onready var credits_btn: Button = $CenterContainer/VBoxContainer/ButtonsVBox/CreditsButton
@onready var quit_btn: Button = $CenterContainer/VBoxContainer/ButtonsVBox/QuitButton
@onready var credits_popup: PopupPanel = $CreditsPopup
@onready var credits_close: Button = $CreditsPopup/CreditsPanel/CreditsVBox/CreditsClose

func _ready() -> void:
	start_btn.pressed.connect(_on_start_pressed)
	continue_btn.pressed.connect(_on_continue_pressed)
	tutorial_btn.pressed.connect(_on_tutorial_pressed)
	credits_btn.pressed.connect(_on_credits_pressed)
	quit_btn.pressed.connect(_on_quit_pressed)
	credits_close.pressed.connect(credits_popup.hide)
	
	# Проверяем есть ли сохранение
	var file = FileAccess.open("user://save_game.json", FileAccess.READ)
	if file:
		file.close()
		continue_btn.disabled = false
	else:
		continue_btn.disabled = true
	
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_start_pressed() -> void:
	# Удаляем старое сохранение
	var file = FileAccess.open("user://save_game.json", FileAccess.WRITE)
	if file:
		file.close()
	get_tree().change_scene_to_file("res://Scenes/Cafe.tscn")

func _on_continue_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/Cafe.tscn")

func _on_tutorial_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/Cafe.tscn")
	# Tutorial покажется автоматически при первой загрузке

func _on_credits_pressed() -> void:
	credits_popup.popup_centered()

func _on_quit_pressed() -> void:
	get_tree().quit()