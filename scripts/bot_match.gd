extends Control

## Menú per a la partida 1 jugador amb bots: es tria la quantitat de bots i el mapa.

var bot_count_input: LineEdit
var status_label: Label
var map_label: Label
var _map_index := 0


func _ready() -> void:
	add_child(Arena.new())

	var panel := UIKit.make_panel()
	panel.position = Vector2(340, 40)
	panel.custom_minimum_size = Vector2(560, 520)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	panel.add_child(box)

	var title := UIKit.make_label("PARTIDA 1 JUGADOR (BOTS)", 34, UIKit.CYAN, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var sub := UIKit.make_label("LIGHT CYCLE MULTIPLAYER", 15, UIKit.MAGENTA, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)

	var name_label := UIKit.make_label("Jugador: %s" % Net.player_name, 15, UIKit.DIM)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(name_label)

	box.add_child(UIKit.make_label("BOTS", 14, UIKit.DIM))
	bot_count_input = UIKit.make_input("2", 1)
	bot_count_input.text = "2"
	bot_count_input.custom_minimum_size = Vector2(80, 40)
	box.add_child(bot_count_input)

	box.add_child(UIKit.make_label("MAPA", 14, UIKit.DIM))
	var map_row := HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 10)
	var prev_btn := UIKit.make_button("<", Color(0.6, 0.7, 0.8))
	prev_btn.custom_minimum_size = Vector2(60, 40)
	prev_btn.pressed.connect(_prev_map)
	map_row.add_child(prev_btn)
	map_label = UIKit.make_label("", 18, UIKit.CYAN, true)
	map_label.custom_minimum_size = Vector2(260, 40)
	map_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	map_row.add_child(map_label)
	var next_btn := UIKit.make_button(">", Color(0.6, 0.7, 0.8))
	next_btn.custom_minimum_size = Vector2(60, 40)
	next_btn.pressed.connect(_next_map)
	map_row.add_child(next_btn)
	box.add_child(map_row)
	_refresh_map_label()

	var start_btn := UIKit.make_button("INICIAR PARTIDA", Color(0.45, 1.0, 0.55))
	start_btn.pressed.connect(_on_start_pressed)
	box.add_child(start_btn)

	var back_btn := UIKit.make_button("TORNAR AL MENÚ", Color(0.55, 0.65, 0.75))
	back_btn.custom_minimum_size = Vector2(320, 38)
	back_btn.pressed.connect(_on_back_pressed)
	box.add_child(back_btn)

	status_label = UIKit.make_label("1 a 5 bots (máx. 6 jugadores)", 13, UIKit.DIM)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status_label)


func _refresh_map_label() -> void:
	var id := Arena.MAP_ORDER[_map_index]
	map_label.text = Arena.get_map_name(id)


func _prev_map() -> void:
	_map_index = (_map_index - 1 + Arena.MAP_ORDER.size()) % Arena.MAP_ORDER.size()
	_refresh_map_label()


func _next_map() -> void:
	_map_index = (_map_index + 1) % Arena.MAP_ORDER.size()
	_refresh_map_label()


func _on_start_pressed() -> void:
	var n := 2
	if bot_count_input != null:
		n = bot_count_input.text.strip_edges().to_int()
	if n < 1:
		n = 1
	if n > 5:
		n = 5
	var map_id: String = Arena.MAP_ORDER[_map_index]
	status_label.text = "Creant partida amb %d bots..." % n
	Net.host_game(Net.player_name, Net.DEFAULT_PORT)
	Net.start_bot_match(n, map_id)
	get_tree().change_scene_to_file("res://scenes/Game.tscn")


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
