extends Control

## Explorador de sales públiques mitjançant el servidor de sales UDP.

var room_name_input: LineEdit
var game_port_input: LineEdit
var room_box: VBoxContainer
var status_label: Label
var code_display: LineEdit
var _online_rooms: Array = []
var _lan_rooms: Array = []
var _refresh_timer: float = 0.0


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
	var code_input := UIKit.make_input("CODI DE SALA", 12)
	code_input.custom_minimum_size = Vector2(260, 42)
	code_row.add_child(code_input)
	var code_btn := UIKit.make_button("UNIR-SE", UIKit.MAGENTA)
	code_btn.custom_minimum_size = Vector2(150, 42)
	code_btn.pressed.connect(func():
		var c := code_input.text.strip_edges().to_upper()
		if c.is_empty():
			status_label.text = "Escriu un codi de sala"
			return
		status_label.text = "Sol·licitant plaça..."
		Net.request_join_room(c)
	)
	code_row.add_child(code_btn)
	box.add_child(code_row)

	box.add_child(HSeparator.new())
	box.add_child(UIKit.make_label("SALES DISPONIBLES", 15, UIKit.DIM))

	room_box = VBoxContainer.new()
	room_box.add_theme_constant_override("separation", 6)
	box.add_child(room_box)

	var back_btn := UIKit.make_button("TORNAR AL MENÚ", UIKit.MAGENTA)
	back_btn.custom_minimum_size = Vector2(300, 42)
	back_btn.pressed.connect(_on_back_pressed)
	box.add_child(back_btn)

	Net.rooms_updated.connect(_on_online_rooms)
	Net.lan_rooms_updated.connect(_on_lan_rooms)
	Net.matchmaker_status.connect(_on_status)
	Net.room_join_ready.connect(_on_join_ready)
	Net.connected_to_lobby.connect(_on_lobby_ready)
	Net.start_lan_discovery()
	Net.request_rooms()


func _on_online_rooms(rooms: Array) -> void:
	_online_rooms = rooms
	_refresh_rooms()


func _on_lan_rooms(rooms: Array) -> void:
	_lan_rooms = rooms
	_refresh_rooms()


func _refresh_rooms() -> void:
	for child in room_box.get_children():
		child.queue_free()
	var all: Array = []
	for r in _lan_rooms:
		all.append(r)
	for r in _online_rooms:
		all.append(r)
	if all.is_empty():
		room_box.add_child(UIKit.make_label("Cap sala detectada. Crea'n una o refresca.", 17, UIKit.DIM))
		return
	for item in all:
		var room: Dictionary = item
		var row := HBoxContainer.new()
		var tag := "LAN" if room.get("lan", false) else "ONLINE"
		var info := UIKit.make_label("[%s] %s   //   CODI: %s" % [tag, room["name"], room["code"]], 17, UIKit.CYAN)
		info.custom_minimum_size = Vector2(430, 32)
		row.add_child(info)
		var btn := UIKit.make_button("UNIR-SE", UIKit.MAGENTA)
		btn.custom_minimum_size = Vector2(150, 36)
		var id: int = room.get("id", -1)
		btn.pressed.connect(_on_join_room.bind(room))
		row.add_child(btn)
		room_box.add_child(row)


func _process(delta: float) -> void:
	_refresh_timer += delta
	if _refresh_timer >= 3.0:
		_refresh_timer = 0.0
		Net.request_rooms()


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
	Net.start_lan_broadcast(room_name_input.text, port)
	_update_room_code()


func _update_room_code() -> void:
	if code_display == null:
		return
	var code := Net.lan_room_code
	if code.is_empty():
		code = Net.mm_room_code
	if code.is_empty():
		code_display.text = "---"
	else:
		code_display.text = code


func _on_join_room(room: Dictionary) -> void:
	status_label.text = "Connectant..."
	if room.get("lan", false):
		Net.join_game(Net.player_name, str(room["ip"]), int(room["port"]))
	else:
		Net.request_join_room(str(room["code"]))


func _on_join_ready(info: Dictionary) -> void:
	status_label.text = "Connectant amb %s..." % info["name"]
	Net.join_game(Net.player_name, str(info["ip"]), int(info["port"]))


func _on_lobby_ready() -> void:
	get_tree().change_scene_to_file("res://scenes/Lobby.tscn")


func _on_status(message: String) -> void:
	status_label.text = message


func _on_back_pressed() -> void:
	Net.stop_lan_broadcast()
	Net.stop_lan_discovery()
	Net.disconnect_matchmaker()
	Net.reset_connection()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
