extends Control

## MenÃº principal simplificat: 2 opcions.

var name_input: LineEdit
var status_label: Label


func _ready() -> void:
	add_child(Arena.new())

	var panel := UIKit.make_panel()
	panel.position = Vector2(388, 28)
	panel.custom_minimum_size = Vector2(504, 620)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	panel.add_child(box)

	var title := UIKit.make_label("NEON RIDERS", 38, UIKit.CYAN, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var sub := UIKit.make_label("LIGHT CYCLE MULTIPLAYER", 15, UIKit.MAGENTA, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)

	box.add_child(UIKit.make_label("NOM DEL JUGADOR", 14, UIKit.DIM))
	name_input = UIKit.make_input("PLAYER 01", 16)
	var saved_name := Net.player_name.strip_edges()
	name_input.text = saved_name if saved_name != "" and saved_name != "PLAYER" else "PLAYER 01"
	box.add_child(name_input)

	var bot_btn := UIKit.make_button("PARTIDA 1 JUGADOR (BOTS)", Color(0.45, 1.0, 0.55))
	bot_btn.pressed.connect(_on_bot_pressed)
	box.add_child(bot_btn)

	var multi_btn := UIKit.make_button("MULTIJUGADOR", UIKit.CYAN)
	multi_btn.pressed.connect(_on_multi_pressed)
	box.add_child(multi_btn)

	var quit_btn := UIKit.make_button("SORTIR", Color(0.55, 0.65, 0.75))
	quit_btn.custom_minimum_size = Vector2(320, 38)
	quit_btn.pressed.connect(get_tree().quit)
	box.add_child(quit_btn)

	status_label = UIKit.make_label("2 a 4 jugadors", 13, UIKit.DIM)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status_label)

	Net.connection_error.connect(_on_connection_error)
	Net.connected_to_lobby.connect(_on_connected_to_lobby)


func _on_bot_pressed() -> void:
	Net.player_name = name_input.text
	status_label.text = "Preparant la partida amb bots..."
	get_tree().change_scene_to_file("res://scenes/BotMatch.tscn")


func _on_multi_pressed() -> void:
	Net.player_name = name_input.text
	status_label.text = "Buscant salas..."
	get_tree().change_scene_to_file("res://scenes/OnlineLobby.tscn")


func _on_connection_error(message: String) -> void:
	status_label.text = "ERROR: " + message


func _on_connected_to_lobby() -> void:
	get_tree().change_scene_to_file("res://scenes/Lobby.tscn")

