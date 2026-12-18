extends Control

## Menú per a la partida 1 jugador amb bots: es tria la quantitat de bots.

var bot_count_input: LineEdit
var status_label: Label


func _ready() -> void:
	add_child(Arena.new())

	var panel := UIKit.make_panel()
	panel.position = Vector2(340, 60)
	panel.custom_minimum_size = Vector2(504, 420)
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

	box.add_child(UIKit.make_label("BOTES", 14, UIKit.DIM))
	bot_count_input = UIKit.make_input("2", 1)
	bot_count_input.text = "2"
	bot_count_input.custom_minimum_size = Vector2(80, 40)
	box.add_child(bot_count_input)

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


func _on_start_pressed() -> void:
	var n := 2
	if bot_count_input != null:
		n = bot_count_input.text.strip_edges().to_int()
	if n < 1:
		n = 1
	if n > 5:
		n = 5
	status_label.text = "Creant partida amb %d bots..." % n
	Net.host_game(Net.player_name, Net.DEFAULT_PORT)
	Net.start_bot_match(n)
	get_tree().change_scene_to_file("res://scenes/Game.tscn")


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
