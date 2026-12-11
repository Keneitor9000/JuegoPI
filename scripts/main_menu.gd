extends Control

## Menú principal simplificat: 2 opcions.

var name_input: LineEdit
var bot_count_input: LineEdit
var status_label: Label
var _skip_lobby := false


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
	name_input.text = "PLAYER 01"
	box.add_child(name_input)

	var bot_count_label := UIKit.make_label("BOTES", 14, UIKit.DIM)
	bot_count_input = UIKit.make_input("2", 12)
	bot_count_input.text = "2"
	bot_count_input.custom_minimum_size = Vector2(80, 40)
	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 10)
	bot_row.add_child(bot_count_label)
	bot_row.add_child(bot_count_input)
	box.add_child(bot_row)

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

	status_label = UIKit.make_label("2 a 6 jugadors", 13, UIKit.DIM)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status_label)

	Net.connection_error.connect(_on_connection_error)
	Net.connected_to_lobby.connect(_on_connected_to_lobby)


func _on_bot_pressed() -> void:
	var n := 2
	if bot_count_input != null:
		n = int(bot_count_input.text.strip_edges().to_int())
	if n < 1:
		n = 1
	if n > 4:
		n = 4
	status_label.text = "Creant partida amb %d bots..." % n
	_skip_lobby = true
	Net.host_game(name_input.text, 7777)
	_skip_lobby = false
	Net.start_bot_match(n)
	get_tree().change_scene_to_file("res://scenes/Game.tscn")


func _on_multi_pressed() -> void:
	status_label.text = "Buscant salas..."
	get_tree().change_scene_to_file("res://scenes/OnlineLobby.tscn")


func _on_connection_error(message: String) -> void:
	status_label.text = "ERROR: " + message


func _on_connected_to_lobby() -> void:
	if _skip_lobby:
		# Partida amb bots: anem directament a la partida, no a la sala.
		_skip_lobby = false
		return
	get_tree().change_scene_to_file("res://scenes/Lobby.tscn")
