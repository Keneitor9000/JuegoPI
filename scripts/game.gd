extends Node2D

## Partida multijugador. L'amfitrió simula i envia instantànies; els clients
## prediuen la seva moto i interpolen la resta.

const TICK_HZ: float = 30.0
const SNAPSHOT_HZ: float = 15.0
const INPUT_HZ: float = 20.0

var match_data: Dictionary
var is_host: bool = false
var my_id: int = 0
var sim: MatchSim = null

var trail_nodes: Dictionary = {}
var bike_nodes: Dictionary = {}
var states: Dictionary = {}
var targets: Dictionary = {}
var player_names: Dictionary = {}
var status_rows: Dictionary = {}

var inputs: Dictionary = {}
var ready_peers: Dictionary = {}
var local_steer: float = 0.0

var tick_acc: float = 0.0
var snap_acc: float = 0.0
var input_acc: float = 0.0
var end_timer: float = 0.0
var ended: bool = false
var results_sent: bool = false
var feed_timer: float = 0.0
var ready_retry: float = 0.0
var wait_ready: float = 0.0

var effects: Node2D
var feed_label: Label
var alive_label: Label
var status_box: VBoxContainer
var _last_alive: int = -1


func _ready() -> void:
	match_data = Net.current_match
	is_host = Net.is_host
	my_id = Net.my_id

	add_child(Arena.new())

	effects = Node2D.new()
	effects.z_index = 12
	add_child(effects)

	var pdata: Dictionary = match_data.get("players", {})
	for id in pdata.keys():
		var info: Dictionary = pdata[id]
		var color: Color = info["color"]
		player_names[id] = info["name"]

		var tr := Trail.new(color)
		add_child(tr)
		trail_nodes[id] = tr

		var b := Bike.new()
		b.setup_network(color)
		add_child(b)
		bike_nodes[id] = b

		if is_host:
			states[id] = {"pos": b.position, "angle": 0.0, "alive": true}
			targets[id] = {"pos": b.position, "angle": 0.0, "alive": true}

	_build_hud()

	if is_host:
		sim = MatchSim.new()
		sim.setup(match_data)
		ready_peers[my_id] = true
		_initialize_visuals(sim.get_snapshot())
	else:
		# mode online: el servidor simula i envia snapshots via Net
		Net.snapshot_received.connect(_on_net_snapshot)

	Net.match_results.connect(_on_results)
	Net.peer_left.connect(_on_peer_left)


func _initialize_visuals(snap: Dictionary) -> void:
	for s in snap["states"]:
		var id: int = s["id"]
		var pos := Vector2(s["x"], s["y"])
		var angle := float(s["a"])
		states[id] = {"pos": pos, "angle": angle, "alive": true}
		targets[id] = {"pos": pos, "angle": angle, "alive": true}
		bike_nodes[id].set_visual_state(pos, angle, true)
		trail_nodes[id].add_point(pos)


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 2
	add_child(hud)

	var title := UIKit.make_label("NEON RIDERS // PARTIDA", 22, UIKit.CYAN, true)
	title.position = Vector2(52, 12)
	hud.add_child(title)

	alive_label = UIKit.make_label("VIVOS: 0", 18, UIKit.MAGENTA)
	alive_label.position = Vector2(52, 44)
	hud.add_child(alive_label)

	status_box = VBoxContainer.new()
	status_box.position = Vector2(1060, 16)
	status_box.add_theme_constant_override("separation", 4)
	hud.add_child(status_box)

	for id in player_names.keys():
		var color: Color = pdata_color(id)
		var row := HBoxContainer.new()
		row.add_child(UIKit.color_chip(color, 13))
		var lbl := UIKit.make_label(str(player_names[id]), 17, color)
		row.add_child(lbl)
		status_box.add_child(row)
		status_rows[id] = lbl

	feed_label = UIKit.make_label("", 26, UIKit.MAGENTA, true)
	feed_label.custom_minimum_size = Vector2(1280, 44)
	feed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feed_label.position = Vector2(0, 100)
	hud.add_child(feed_label)

	var controls := UIKit.make_label("A / LEFT  GIRAR ESQUERRA     D / RIGHT  GIRAR DRETA", 16, Color(0.45, 0.85, 1.0, 0.75))
	controls.custom_minimum_size = Vector2(1280, 24)
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.position = Vector2(0, 684)
	hud.add_child(controls)

	var scan := Scanlines.new()
	var scan_layer := CanvasLayer.new()
	scan_layer.layer = 1
	add_child(scan_layer)
	scan_layer.add_child(scan)


func pdata_color(id: int) -> Color:
	var pdata: Dictionary = match_data.get("players", {})
	var info: Dictionary = pdata[id]
	return info["color"]


func _read_input() -> float:
	var steer := 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		steer -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		steer += 1.0
	var joy := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	if absf(joy) > 0.25:
		steer = joy
	return steer


func _physics_process(delta: float) -> void:
	local_steer = _read_input()

	if ended:
		if is_host:
			end_timer -= delta
			if end_timer <= 0.0 and not results_sent:
				results_sent = true
				Net.report_results(sim.get_results())
		return

	if is_host:
		inputs[my_id] = local_steer
		# Espera només als humans (el host i els clients); els bots actuen sols.
		var expected_ready := 0
		for id in player_names.keys():
			var info: Dictionary = match_data.get("players", {})[id]
			if not bool(info.get("bot", false)):
				expected_ready += 1
		if ready_peers.size() < maxi(expected_ready, 1):
			wait_ready += delta
			if wait_ready < 5.0:
				return
		wait_ready = 0.0
		tick_acc += delta
		var step := 1.0 / TICK_HZ
		while tick_acc >= step:
			sim.tick(step, inputs)
			tick_acc -= step
		if sim.alive_count() <= 1:
			ended = true
			end_timer = 2.0
		snap_acc += delta
		if snap_acc >= 1.0 / SNAPSHOT_HZ:
			snap_acc = 0.0
			var snap := sim.get_snapshot()
			apply_snapshot(snap)
			receive_snapshot.rpc(snap)
	else:
		# client online: enviar input al servidor
		if Net.my_id == 0:
			return
		input_acc += delta
		if input_acc >= 1.0 / INPUT_HZ:
			input_acc = 0.0
			Net.send_input(local_steer)


func _process(delta: float) -> void:
	if ended:
		# La partida s'ha acabat: congelem totes les motos on estan.
		for id in bike_nodes.keys():
			bike_nodes[id].visible = bool(states.get(id, {}).get("alive", false))
		_update_hud()
		if feed_timer > 0.0:
			feed_timer -= delta
			if feed_timer <= 0.0:
				feed_label.text = ""
		return

	for id in targets.keys():
		var t: Dictionary = targets[id]
		var s: Dictionary = states[id]
		var node: Bike = bike_nodes[id]
		if not s["alive"]:
			node.visible = false
			continue

		if int(id) == my_id:
			var predicted: Vector2 = s["pos"] + Vector2.from_angle(float(s["angle"])) * MatchSim.SPEED * delta
			if local_steer != 0.0:
				s["angle"] = float(s["angle"]) + local_steer * MatchSim.TURN * delta
			if predicted.distance_to(t["pos"]) > 80.0:
				s["pos"] = t["pos"]
			else:
				s["pos"] = predicted.lerp(t["pos"], clampf(delta * 3.0, 0.0, 1.0))
			s["angle"] = lerp_angle(float(s["angle"]), float(t["angle"]), clampf(delta * 3.0, 0.0, 1.0))
		else:
			var k := clampf(delta * 14.0, 0.0, 1.0)
			s["pos"] = (s["pos"] as Vector2).lerp(t["pos"], k)
			s["angle"] = lerp_angle(float(s["angle"]), float(t["angle"]), k)
		node.set_visual_state(s["pos"], s["angle"], true)

	if feed_timer > 0.0:
		feed_timer -= delta
		if feed_timer <= 0.0:
			feed_label.text = ""

	_update_hud()


func _update_hud(force: bool = false) -> void:
	var alive := 0
	for id in states.keys():
		if states[id]["alive"]:
			alive += 1
	if not force and alive == _last_alive:
		return
	_last_alive = alive
	alive_label.text = "VIVOS: %d / %d" % [alive, player_names.size()]
	for id in status_rows.keys():
		var is_alive := bool(states.get(id, {}).get("alive", true))
		var suffix := "  VIV" if is_alive else "  OUT"
		status_rows[id].text = str(player_names[id]) + suffix


func apply_snapshot(snap: Dictionary) -> void:
	for s in snap.get("states", []):
		var id: int = int(s["id"])
		var pos := Vector2(float(s["x"]), float(s["y"]))
		var angle := float(s["a"])
		var alive := bool(s["alive"])
		_ensure_player_nodes(id)
		targets[id] = {"pos": pos, "angle": angle, "alive": alive}
		if not states.has(id):
			states[id] = {"pos": pos, "angle": angle, "alive": alive}
		if not alive:
			states[id]["alive"] = false
		# fallback robust: assegurar que la estela segueix la moto
		if alive and trail_nodes.has(id):
			trail_nodes[id].add_point(pos)

	var points = snap.get("points", {})
	if typeof(points) == TYPE_DICTIONARY:
		for key in points.keys():
			var id := int(str(key))
			if not trail_nodes.has(id):
				continue
			var arr = points[key]
			if typeof(arr) != TYPE_ARRAY:
				continue
			for p in arr:
				var pt := _to_vec2(p)
				if pt != null:
					trail_nodes[id].add_point(pt)

	for d in snap.get("deaths", []):
		_on_death(d)


func _on_death(d: Dictionary) -> void:
	var pos := _to_vec2(d.get("pos", Vector2.ZERO))
	if pos == null:
		pos = Vector2.ZERO
	var col := _to_color(d.get("color", Color.WHITE))
	effects.add_child(Explosion.new(pos, col))
	feed_label.text = "%s  ELIMINAT  //  %s" % [str(d.get("name", "?")), str(d.get("reason", ""))]
	feed_timer = 2.0
	_update_hud()


func _to_vec2(v):
	if typeof(v) == TYPE_VECTOR2:
		return v
	if typeof(v) == TYPE_DICTIONARY:
		return Vector2(float(v.get("x", 0.0)), float(v.get("y", 0.0)))
	return null


func _ensure_player_nodes(id: int) -> void:
	if trail_nodes.has(id) and bike_nodes.has(id):
		return
	var color := Color.WHITE
	var pname := "PLAYER"
	var pdata: Dictionary = match_data.get("players", {})
	if pdata.has(id):
		var info: Dictionary = pdata[id]
		color = _to_color(info.get("color", Color.WHITE))
		pname = str(info.get("name", "PLAYER"))
	else:
		# intentar trobar per string key
		for k in pdata.keys():
			if int(str(k)) == id:
				var info2: Dictionary = pdata[k]
				color = _to_color(info2.get("color", Color.WHITE))
				pname = str(info2.get("name", "PLAYER"))
				break
	if not trail_nodes.has(id):
		var tr := Trail.new(color)
		add_child(tr)
		trail_nodes[id] = tr
	if not bike_nodes.has(id):
		var b := Bike.new()
		b.setup_network(color)
		add_child(b)
		bike_nodes[id] = b
		player_names[id] = pname


func _to_color(v) -> Color:
	if typeof(v) == TYPE_COLOR:
		return v
	if typeof(v) == TYPE_STRING:
		return Color.html(v)
	if typeof(v) == TYPE_DICTIONARY:
		return Color(float(v.get("r", 1)), float(v.get("g", 1)), float(v.get("b", 1)), float(v.get("a", 1)))
	return Color.WHITE


@rpc("any_peer", "call_local", "reliable")
func announce_ready() -> void:
	if multiplayer.is_server():
		ready_peers[multiplayer.get_remote_sender_id()] = true


@rpc("any_peer", "call_remote", "unreliable")
func receive_input(steer: float) -> void:
	if multiplayer == null or not multiplayer.is_server():
		return
	inputs[multiplayer.get_remote_sender_id()] = steer


@rpc("call_remote", "unreliable")
func receive_snapshot(snap: Dictionary) -> void:
	apply_snapshot(snap)


func _on_net_snapshot(snap: Dictionary) -> void:
	apply_snapshot(snap)


func _on_peer_left(id: int) -> void:
	if is_host and sim != null and not ended:
		sim.kill_disconnected(id)


func _on_results(_results: Array) -> void:
	if not results_sent:
		results_sent = true
	get_tree().change_scene_to_file("res://scenes/Results.tscn")
