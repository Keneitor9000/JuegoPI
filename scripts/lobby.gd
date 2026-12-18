extends Control

## Sala d'espera: mostra els jugadors connectats i deixa iniciar la partida.

var info_label: Label
var code_display: LineEdit
var player_box: VBoxContainer
var start_btn: Button
var status_label: Label


func _ready() -> void:
	add_child(Arena.new())

	var panel := UIKit.make_panel()
	panel.position = Vector2(340, 100)
	panel.custom_minimum_size = Vector2(600, 520)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var title := UIKit.make_label("SALA D'ESPERA", 34, UIKit.CYAN, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	info_label = UIKit.make_label("", 16, UIKit.MAGENTA)
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(info_label)

	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 10)
	code_row.add_child(UIKit.make_label("CODI DE SALA:", 15, UIKit.DIM))
	code_display = UIKit.make_input("CODI", 12)
	code_display.text = "---"
	code_display.editable = false
	code_display.custom_minimum_size = Vector2(220, 40)
	code_row.add_child(code_display)
	box.add_child(code_row)

	box.add_child(HSeparator.new())
	box.add_child(UIKit.make_label("JUGADORS CONNECTATS", 15, UIKit.DIM))

	player_box = VBoxContainer.new()
	player_box.add_theme_constant_override("separation", 8)
	box.add_child(player_box)

	box.add_child(HSeparator.new())

	start_btn = UIKit.make_button("INICIAR PARTIDA", UIKit.CYAN)
	start_btn.pressed.connect(_on_start_pressed)
	box.add_child(start_btn)

	var quit_btn := UIKit.make_button("SORTIR DE LA SALA", Color(0.6, 0.65, 0.75))
	quit_btn.custom_minimum_size = Vector2(320, 42)
	quit_btn.pressed.connect(_on_quit_pressed)
	box.add_child(quit_btn)

	status_label = UIKit.make_label("", 15, UIKit.DIM)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status_label)

	Net.players_updated.connect(_refresh)
	Net.match_started.connect(_on_match_started)
	Net.connection_error.connect(_on_connection_error)
	Net.server_lost.connect(_on_server_lost)
	Net.kicked.connect(_on_kicked)
	_refresh()


func _refresh() -> void:
	for child in player_box.get_children():
		child.queue_free()

	var ids: Array = Net.players.keys()
	ids.sort()
	for id in ids:
		var info: Dictionary = Net.players[id]
		var color: Color = info["color"]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(UIKit.color_chip(color, 16))
		var suffix := "  (TU)" if id == Net.my_id else ""
		var name_label := UIKit.make_label("%s%s" % [info["name"], suffix], 20, color)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		if Net.is_leader and id == Net.my_id:
			row.add_child(UIKit.make_label("[LIDER]", 14, UIKit.DIM))
		elif Net.is_leader and id != Net.my_id:
			var kick_btn := UIKit.make_button("EXPULSAR", Color(1.0, 0.45, 0.45))
			kick_btn.custom_minimum_size = Vector2(120, 34)
			kick_btn.pressed.connect(func(): Net.kick_player(int(id)))
			row.add_child(kick_btn)
		player_box.add_child(row)

	var n := ids.size()
	info_label.text = "SALA: %s  //  %d/4 JUGADORS" % [Net.current_room_code, n]

	start_btn.visible = Net.is_leader
	start_btn.disabled = n < 2
	status_label.text = "Calen almenys 2 jugadors" if n < 2 else "Sala a punt"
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


func _local_address() -> String:
	for ip in IP.get_local_addresses():
		if not ip.begins_with("127") and not ip.begins_with("::"):
			return ip
	return "127.0.0.1"


func _on_start_pressed() -> void:
	Net.request_start_match()


func _on_quit_pressed() -> void:
	Net.leave_room()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")


func _on_match_started() -> void:
	Net.unregister_room()
	Net.stop_lan_broadcast()
	get_tree().change_scene_to_file("res://scenes/Game.tscn")


func _on_connection_error(message: String) -> void:
	status_label.text = "ERROR: " + message


func _on_server_lost() -> void:
	status_label.text = "Servidor desconnectat"
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")


func _on_kicked(message: String) -> void:
	status_label.text = message
	get_tree().change_scene_to_file("res://scenes/OnlineLobby.tscn")

