extends Control

## Explorador de sales públiques mitjançant el servidor de sales UDP.

var room_name_input: LineEdit
var game_port_input: LineEdit
var room_box: VBoxContainer
var status_label: Label


func _ready() -> void:
	add_child(Arena.new())

	var panel := UIKit.make_panel()
	panel.position = Vector2(280, 70)
	panel.custom_minimum_size = Vector2(720, 580)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var title := UIKit.make_label("SALES ONLINE", 34, UIKit.CYAN, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	status_label = UIKit.make_label("Carregant sales...", 15, UIKit.MAGENTA)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status_label)

	box.add_child(UIKit.make_label("NOM DE LA SALA A CREAR  //  PORT DE JOC", 14, UIKit.DIM))
	var create_row := HBoxContainer.new()
	create_row.add_theme_constant_override("separation", 10)
	room_name_input = UIKit.make_input("SALA NEON", 24)
	room_name_input.text = "SALA NEON"
	room_name_input.custom_minimum_size = Vector2(280, 42)
	game_port_input = UIKit.make_input("7777", 5)
	game_port_input.text = "7777"
	game_port_input.custom_minimum_size = Vector2(100, 42)
	create_row.add_child(room_name_input)
	create_row.add_child(game_port_input)
	box.add_child(create_row)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	var create_btn := UIKit.make_button("CREAR SALA ONLINE", UIKit.CYAN)
	create_btn.custom_minimum_size = Vector2(300, 46)
	create_btn.pressed.connect(_on_create_pressed)
	buttons.add_child(create_btn)
	var refresh_btn := UIKit.make_button("REFRESCAR", Color(0.6, 0.7, 0.8))
	refresh_btn.custom_minimum_size = Vector2(160, 46)
	refresh_btn.pressed.connect(Net.request_rooms)
	buttons.add_child(refresh_btn)
	box.add_child(buttons)

	box.add_child(HSeparator.new())
	box.add_child(UIKit.make_label("SALES DISPONIBLES", 15, UIKit.DIM))

	room_box = VBoxContainer.new()
	room_box.add_theme_constant_override("separation", 6)
	box.add_child(room_box)

	var back_btn := UIKit.make_button("TORNAR AL MENÚ", UIKit.MAGENTA)
	back_btn.custom_minimum_size = Vector2(300, 42)
	back_btn.pressed.connect(_on_back_pressed)
	box.add_child(back_btn)

	Net.rooms_updated.connect(_refresh_rooms)
	Net.matchmaker_status.connect(_on_status)
	Net.room_join_ready.connect(_on_join_ready)
	Net.connected_to_lobby.connect(_on_lobby_ready)
	Net.request_rooms()


func _refresh_rooms(rooms: Array) -> void:
	for child in room_box.get_children():
		child.queue_free()
	if rooms.is_empty():
		room_box.add_child(UIKit.make_label("Cap sala oberta. Crea'n una!", 17, UIKit.DIM))
		return
	for item in rooms:
		var room: Dictionary = item
		var row := HBoxContainer.new()
		var info := UIKit.make_label("%s   //   %s:%d" % [room["name"], room["ip"], room["port"]], 18, UIKit.CYAN)
		info.custom_minimum_size = Vector2(430, 32)
		row.add_child(info)
		var btn := UIKit.make_button("UNIR-SE", UIKit.MAGENTA)
		btn.custom_minimum_size = Vector2(150, 36)
		var id: int = room["id"]
		btn.pressed.connect(_on_join_pressed.bind(id))
		row.add_child(btn)
		room_box.add_child(row)


func _game_port() -> int:
	var p := game_port_input.text.strip_edges().to_int()
	if p < 1024 or p > 65535:
		return Net.DEFAULT_PORT
	return p


func _on_create_pressed() -> void:
	var port := _game_port()
	status_label.text = "Obrint la sala..."
	Net.host_game(Net.player_name, port)
	Net.register_room(room_name_input.text, port)


func _on_join_pressed(id: int) -> void:
	status_label.text = "Sol·licitant plaça..."
	Net.request_join_room(id)


func _on_join_ready(info: Dictionary) -> void:
	status_label.text = "Connectant amb %s..." % info["name"]
	Net.join_game(Net.player_name, str(info["ip"]), int(info["port"]))


func _on_lobby_ready() -> void:
	get_tree().change_scene_to_file("res://scenes/Lobby.tscn")


func _on_status(message: String) -> void:
	status_label.text = message


func _on_back_pressed() -> void:
	Net.disconnect_matchmaker()
	Net.reset_connection()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
