extends Control

## Pantalla final: guanyador i ordre d'eliminació.

func _ready() -> void:
	add_child(Arena.new())

	var panel := UIKit.make_panel()
	panel.position = Vector2(330, 95)
	panel.custom_minimum_size = Vector2(620, 540)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var title := UIKit.make_label("RESULTATS", 34, UIKit.MAGENTA, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var results: Array = Net.last_results
	if results.is_empty():
		box.add_child(UIKit.make_label("PARTIDA FINALITZADA", 22, UIKit.CYAN, true))
	else:
		var winner: Dictionary = results[0]
		var wc: Color = winner["color"]
		var winner_title := UIKit.make_label("GUANYADOR", 16, UIKit.DIM, true)
		winner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(winner_title)
		var winner_row := HBoxContainer.new()
		winner_row.add_child(UIKit.color_chip(wc, 22))
		var wlabel := UIKit.make_label(str(winner["name"]), 34, wc, true)
		winner_row.add_child(wlabel)
		box.add_child(winner_row)

		box.add_child(HSeparator.new())
		box.add_child(UIKit.make_label("CLASSIFICACIÓ", 15, UIKit.DIM))

		for entry in results:
			var e: Dictionary = entry
			if int(e["place"]) == 1:
				continue
			var color: Color = e["color"]
			var row := HBoxContainer.new()
			row.add_child(UIKit.make_label("#%d" % int(e["place"]), 20, UIKit.DIM, true))
			row.add_child(UIKit.color_chip(color, 15))
			var reason := str(e["reason"])
			var suffix := "  //  " + reason if not reason.is_empty() else ""
			row.add_child(UIKit.make_label(str(e["name"]) + suffix, 19, color))
			box.add_child(row)

	box.add_child(HSeparator.new())

	if Net.is_leader or Net.is_host:
		var again := UIKit.make_button("JUGAR DE NOU", UIKit.CYAN)
		again.pressed.connect(_on_replay_pressed)
		box.add_child(again)

	var menu := UIKit.make_button("TORNAR AL MENÚ", UIKit.MAGENTA)
	menu.pressed.connect(_on_menu_pressed)
	box.add_child(menu)

	Net.match_started.connect(_on_match_started)
	Net.server_lost.connect(_on_menu_pressed)


func _on_replay_pressed() -> void:
	if Net.bot_match_count > 0:
		Net.start_bot_match(Net.bot_match_count)
	else:
		Net.request_start_match()


func _on_menu_pressed() -> void:
	Net.leave_room()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")


func _on_match_started() -> void:
	get_tree().change_scene_to_file("res://scenes/Game.tscn")
