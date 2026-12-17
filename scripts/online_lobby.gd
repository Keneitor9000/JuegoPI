extends Control

## Lobby online: connecta al servidor, crea/unix sala per codi.

var room_name_input: LineEdit
var room_box: VBoxContainer
var status_label: Label
var code_display: LineEdit
var code_input: LineEdit


func _ready() -> void:
	add_child(Arena.new())

	var panel := UIKit.make_panel()
	panel.position = Vector2(280, 70)
	panel.custom_minimum_size = Vector2(720, 580)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var title := UIKit.make_label("MULTIJUGADOR ONLINE", 34, UIKit.CYAN, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	status_label = UIKit.make_label("Connectant al servidor...", 15, UIKit.MAGENTA)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status_label)

	box.add_child(UIKit.make_label("NOM DE LA SALA", 14, UIKit.DIM))
	room_name_input = UIKit.make_input("SALA NEON", 24)
	room_name_input.text = "SALA NEON"
	room_name_input.custom_minimum_size = Vector2(420, 42)
	box.add_child(room_name_input)

	var create_btn := UIKit.make_button("CREAR SALA", UIKit.CYAN)
	create_btn.custom_minimum_size = Vector2(300, 46)
	create_btn.pressed.connect(_on_create_pressed)
	box.add_child(create_btn)

	var code_row2 := HBoxContainer.new()
	code_row2.add_theme_constant_override("separation", 10)
	var code_title := UIKit.make_label("CODI DE SALA:", 15, UIKit.CYAN)
	code_row2.add_child(code_title)
	code_display = UIKit.make_input("CODI", 12)
	code_display.text = "---"
	code_display.editable = false
	code_display.custom_minimum_size = Vector2(220, 40)
	code_row2.add_child(code_display)
	box.add_child(code_row2)

	box.add_child(HSeparator.new())

	box.add_child(UIKit.make_label("UNIR-SE PER CODI", 15, UIKit.DIM))
	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 10)
	code_input = UIKit.make_input("CODI DE SALA", 12)
	code_input.custom_minimum_size = Vector2(260, 42)
	code_row.add_child(code_input)
	var code_btn := UIKit.make_button("UNIR-SE", UIKit.MAGENTA)
	code_btn.custom_minimum_size = Vector2(150, 42)
	code_btn.pressed.connect(_on_join_pressed)
	code_row.add_child(code_btn)
	box.add_child(code_row)

	box.add_child(HSeparator.new())

	var back_btn := UIKit.make_button("TORNAR AL MENÚ", Color(0.55, 0.65, 0.75))
	back_btn.custom_minimum_size = Vector2(300, 42)
	back_btn.pressed.connect(_on_back_pressed)
	box.add_child(back_btn)

	Net.matchmaker_status.connect(_on_status)
	Net.connection_error.connect(_on_error)
	Net.connected_to_lobby.connect(_on_lobby_ready)
	Net.players_updated.connect(_update_room_code)

	# connectar al servidor
	Net.player_name = Net.player_name
	Net.connect_to_game_server()


func _on_create_pressed() -> void:
	status_label.text = "Creant sala..."
	Net.create_online_room(Net.player_name, room_name_input.text)
	_update_room_code()


func _on_join_pressed() -> void:
	var c := code_input.text.strip_edges().to_upper()
	if c.is_empty():
		status_label.text = "Escriu un codi de sala"
		return
	status_label.text = "Unint-se a la sala..."
	Net.join_online_room(Net.player_name, c)


func _on_lobby_ready() -> void:
	_update_room_code()
	get_tree().change_scene_to_file("res://scenes/Lobby.tscn")


func _update_room_code() -> void:
	if code_display == null:
		return
	var code := Net.current_room_code
	if code == "":
		code = Net.lan_room_code
	if code == "":
		code = "---"
	code_display.text = code


func _on_status(message: String) -> void:
	status_label.text = message


func _on_error(message: String) -> void:
	status_label.text = "ERROR: " + message


func _on_back_pressed() -> void:
	Net.leave_room()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
