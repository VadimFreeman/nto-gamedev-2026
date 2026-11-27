extends Control

# Results.gd - экран результатов

@onready var restart_btn: Button = $Panel/VBoxContainer/ButtonsContainer/RestartButton
@onready var menu_btn: Button = $Panel/VBoxContainer/ButtonsContainer/MenuButton
@onready var quit_btn: Button = $Panel/VBoxContainer/ButtonsContainer/QuitButton

func _ready() -> void:
	restart_btn.pressed.connect(_on_restart)
	menu_btn.pressed.connect(_on_menu)
	quit_btn.pressed.connect(_on_quit)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_restart() -> void:
	hide()
	GameManager.start_new_game()

func _on_menu() -> void:
	hide()
	get_tree().change_scene_to_file("res://Scenes/MainMenu.tscn")

func _on_quit() -> void:
	get_tree().quit()