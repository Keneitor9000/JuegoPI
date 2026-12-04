extends Control

## Menú principal: crear/unir-se a salas (LAN + online) sin escribir IP.

var name_input: LineEdit
var ip_input: LineEdit
var port_input: LineEdit
var mm_ip_input: LineEdit
var mm_port_input: LineEdit
var status_label: Label
var advanced_box: VBoxContainer
var bot_count_input: LineEdit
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

	var online_btn := UIKit.make_button("BUSCAR / CREAR SALAS", UIKit.CYAN)
	online_btn.pressed.connect(_on_online_pressed)
	box.add_child(online_btn)

	var bot_count_label := UIKit.make_label("BOTES  //  JUGADORS TOTALS", 14, UIKit.DIM)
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

	var quit_btn := UIKit.make_button("SORTIR", Color(0.55, 0.65, 0.75))
	quit_btn.custom_minimum_size = Vector2(320, 38)
	quit_btn.pressed.connect(get_tree().quit)
	box.add_child(quit_btn)

	box.add_child(HSeparator.new())

	# Opcions avançades (ocultes per defecte).
	var adv_toggle := UIKit.make_button("Opcions avançades ▾", Color(0.5, 0.6, 0.7))
	adv_toggle.custom_minimum_size = Vector2(320, 34)
	box.add_child(adv_toggle)

	advanced_box = VBoxContainer.new()
	advanced_box.add_theme_constant_override("separation", 8)
	advanced_box.visible = false
	box.add_child(advanced_box)

	advanced_box.add_child(UIKit.make_label("CONNEXIÓ DIRECTA  //  IP I PORT DEL HOST", 13, UIKit.DIM))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	ip_input = UIKit.make_input("127.0.0.1", 64)
	ip_input.text = "127.0.0.1"
	ip_input.custom_minimum_size = Vector2(220, 40)
	port_input = UIKit.make_input("7777", 5)
	port_input.text = "7777"
	port_input.custom_minimum_size = Vector2(110, 40)
	row.add_child(ip_input)
	row.add_child(port_input)
	advanced_box.add_child(row)

	var host_btn := UIKit.make_button("CREAR SALA (DIRECTA)", UIKit.CYAN)
	host_btn.custom_minimum_size = Vector2(320, 40)
	host_btn.pressed.connect(_on_host_pressed)
	advanced_box.add_child(host_btn)

	var join_btn := UIKit.make_button("UNIR-SE (DIRECTA)", UIKit.MAGENTA)
	join_btn.custom_minimum_size = Vector2(320, 40)
	join_btn.pressed.connect(_on_join_pressed)
	advanced_box.add_child(join_btn)

	advanced_box.add_child(UIKit.make_label("SERVIDOR DE SALES", 13, UIKit.DIM))
	mm_ip_input = UIKit.make_input("127.0.0.1", 64)
	mm_ip_input.text = "127.0.0.1"
	mm_ip_input.custom_minimum_size = Vector2(220, 40)
	mm_port_input = UIKit.make_input("7778", 5)
	mm_port_input.text = "7778"
	mm_port_input.custom_minimum_size = Vector2(110, 40)
	var mm_row := HBoxContainer.new()
	mm_row.add_theme_constant_override("separation", 10)
	mm_row.add_child(mm_ip_input)
	mm_row.add_child(mm_port_input)
	advanced_box.add_child(mm_row)

	adv_toggle.pressed.connect(func():
		advanced_box.visible = not advanced_box.visible
		adv_toggle.text = "Opcions avançades ▴" if advanced_box.visible else "Opcions avançades ▾"
	)

	status_label = UIKit.make_label("2 a 6 jugadors", 13, UIKit.DIM)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status_label)

	Net.connection_error.connect(_on_connection_error)
	Net.connected_to_lobby.connect(_on_connected_to_lobby)


func _get_port() -> int:
	var p := port_input.text.strip_edges().to_int()
	if p < 1024 or p > 65535:
		return Net.DEFAULT_PORT
	return p


func _on_host_pressed() -> void:
	status_label.text = "OBRINT SALA..."
	Net.host_game(name_input.text, _get_port())


func _on_join_pressed() -> void:
	status_label.text = "CONNECTANT..."
	Net.join_game(name_input.text, ip_input.text.strip_edges(), _get_port())


func _on_online_pressed() -> void:
	Net.player_name = name_input.text.strip_edges().to_upper()
	var p := mm_port_input.text.strip_edges().to_int()
	if p < 1024 or p > 65535:
		p = 7778
	status_label.text = "CONNECTANT AMB EL SERVIDOR DE SALES..."
	Net.connect_matchmaker(mm_ip_input.text.strip_edges(), p)
	get_tree().change_scene_to_file("res://scenes/OnlineLobby.tscn")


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


func _on_connection_error(message: String) -> void:
	status_label.text = "ERROR: " + message


func _on_connected_to_lobby() -> void:
	if _skip_lobby:
		# Partida amb bots: anem directament a la partida, no a la sala.
		_skip_lobby = false
		return
	get_tree().change_scene_to_file("res://scenes/Lobby.tscn")