extends Control

## Menú principal: crear sala o unirse a una sala existente.

var name_input: LineEdit
var ip_input: LineEdit
var port_input: LineEdit
var status_label: Label


func _ready() -> void:
	var bg := Arena.new()
	add_child(bg)

	var panel := UIKit.make_panel()
	panel.position = Vector2(390, 120)
	panel.custom_minimum_size = Vector2(500, 480)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var title := UIKit.make_label("NEON RIDERS", 40, UIKit.CYAN, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var sub := UIKit.make_label("LIGHT CYCLE MULTIPLAYER", 16, UIKit.MAGENTA, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)

	box.add_child(UIKit.make_label("NOM DEL JUGADOR", 15, UIKit.DIM))
	name_input = UIKit.make_input("PLAYER 01", 16)
	name_input.text = "PLAYER 01"
	box.add_child(name_input)

	box.add_child(UIKit.make_label("ADREÇA IP I PORT DEL SERVIDOR", 15, UIKit.DIM))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	ip_input = UIKit.make_input("127.0.0.1", 64)
	ip_input.text = "127.0.0.1"
	ip_input.custom_minimum_size = Vector2(220, 44)
	port_input = UIKit.make_input("7777", 5)
	port_input.text = "7777"
	port_input.custom_minimum_size = Vector2(110, 44)
	row.add_child(ip_input)
	row.add_child(port_input)
	box.add_child(row)

	box.add_child(HSeparator.new())

	var host_btn := UIKit.make_button("CREAR SALA", UIKit.CYAN)
	host_btn.pressed.connect(_on_host_pressed)
	box.add_child(host_btn)

	var join_btn := UIKit.make_button("UNIR-SE A LA SALA", UIKit.MAGENTA)
	join_btn.pressed.connect(_on_join_pressed)
	box.add_child(join_btn)

	var quit_btn := UIKit.make_button("SORTIR", Color(0.55, 0.65, 0.75))
	quit_btn.custom_minimum_size = Vector2(320, 40)
	quit_btn.pressed.connect(get_tree().quit)
	box.add_child(quit_btn)

	status_label = UIKit.make_label("2 a 6 jugadors  //  QUALSEVOL PORT", 14, UIKit.DIM)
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


func _on_connection_error(message: String) -> void:
	status_label.text = "ERROR: " + message


func _on_connected_to_lobby() -> void:
	get_tree().change_scene_to_file("res://scenes/Lobby.tscn")
