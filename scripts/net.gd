extends Node

## Xarxa online via WebSocket (JSON) + mode bots local.
## Client web/desktop es connecta a un servidor Node (server/index.js).

const DEFAULT_PORT: int = 9080
const MAX_PLAYERS: int = 4
const DEFAULT_SERVER_URL := "wss://game.onrender.com/ws"

const COLORS := [
	Color(0.18, 0.94, 1.00),
	Color(1.00, 0.22, 0.70),
	Color(0.40, 1.00, 0.48),
	Color(1.00, 0.78, 0.20),
	Color(0.66, 0.48, 1.00),
	Color(1.00, 0.42, 0.22),
]

signal players_updated()
signal match_started()
signal match_results(results: Array)
signal connection_error(message: String)
signal connected_to_lobby()
signal peer_left(id: int)
signal server_lost()
signal rooms_updated(rooms: Array)
signal matchmaker_status(message: String)
signal room_join_ready(info: Dictionary)
signal lan_rooms_updated(rooms: Array)
signal snapshot_received(snap: Dictionary)
signal kicked(message: String)

var player_name: String = "PLAYER"
var host_address: String = ""
var host_port: int = DEFAULT_PORT
var players: Dictionary = {}      # id -> { "name": String, "color": Color }
var is_host: bool = false
var is_leader: bool = false
var my_id: int = 0
var current_match: Dictionary = {}
var last_results: Array = []
var bot_match_count: int = 0
var last_snapshot: Dictionary = {}

# --- client online ---
var server_url: String = DEFAULT_SERVER_URL
var _ws: WebSocketPeer = WebSocketPeer.new()
var _ws_connected: bool = false
var _ws_connecting: bool = false
var current_room_code: String = ""
var current_room_name: String = ""
var _pending_create_room_name: String = ""
var _pending_join_code: String = ""

# compat antics
var mm_udp = null
var mm_address: String = ""
var mm_port: int = 7778
var mm_room_name: String = ""
var mm_room_code: String = ""
var mm_game_port: int = DEFAULT_PORT
var mm_room_id: int = -1
var mm_room_registered: bool = false
var mm_heartbeat: float = 0.0
var rooms: Array = []
var pending_join: Dictionary = {}
var lan_udp = null
var lan_broadcasting: bool = false
var lan_room_code: String = ""
var lan_room_name: String = ""
var lan_game_port: int = 0
var lan_broadcast_timer: float = 0.0
var lan_rooms: Dictionary = {}


func _ready() -> void:
	if OS.has_feature("web"):
		server_url = _default_web_server_url()


func _default_web_server_url() -> String:
	if OS.has_feature("web"):
		var proto := str(JavaScriptBridge.eval("window.location.protocol"))
		var host := str(JavaScriptBridge.eval("window.location.host"))
		var scheme := "wss" if proto == "https:" else "ws"
		return "%s://%s/ws" % [scheme, host]
	return DEFAULT_SERVER_URL


func _process(_delta: float) -> void:
	_poll_ws()


func _poll_ws() -> void:
	if _ws == null:
		return
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_CLOSED:
		if _ws_connecting or _ws_connected:
			var was := _ws_connected
			_ws_connecting = false
			_ws_connected = false
			if was:
				server_lost.emit()
			else:
				connection_error.emit("No s'ha pogut connectar amb el servidor")
		return

	_ws.poll()
	state = _ws.get_ready_state()

	if state == WebSocketPeer.STATE_OPEN:
		if not _ws_connected:
			_ws_connected = true
			_ws_connecting = false
			matchmaker_status.emit("Connectat al servidor")
			_send({"type": "hello", "name": player_name})
			_send({"type": "list_rooms"})
			# accions pendents
			if _pending_create_room_name != "":
				var rn := _pending_create_room_name
				_pending_create_room_name = ""
				_send({"type": "create_room", "room_name": rn, "name": player_name})
			elif _pending_join_code != "":
				var c := _pending_join_code
				_pending_join_code = ""
				_send({"type": "join_room", "code": c, "name": player_name})

		while _ws.get_available_packet_count() > 0:
			var pkt := _ws.get_packet()
			var txt := pkt.get_string_from_utf8()
			var parsed = JSON.parse_string(txt)
			if typeof(parsed) == TYPE_DICTIONARY:
				_handle_server_msg(parsed)


func _send(obj: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(obj))


func connect_to_game_server(url: String = "") -> void:
	if url.strip_edges() != "":
		server_url = url.strip_edges()
	if _ws_connected:
		matchmaker_status.emit("Connectat al servidor")
		return
	if _ws_connecting:
		return
	_ws = WebSocketPeer.new()
	var err := _ws.connect_to_url(server_url)
	if err != OK:
		connection_error.emit("No s'ha pogut connectar al servidor (%d)" % err)
		return
	_ws_connecting = true
	matchmaker_status.emit("Connectant al servidor...")


func _handle_server_msg(msg: Dictionary) -> void:
	var t := str(msg.get("type", ""))
	match t:
		"hello_ack":
			my_id = int(msg.get("id", 0))
		"room_state":
			current_room_code = str(msg.get("code", ""))
			current_room_name = str(msg.get("room_name", ""))
			lan_room_code = current_room_code
			mm_room_code = current_room_code
			players = _normalize_players(msg.get("players", {}))
			var you_id := int(msg.get("you", 0))
			if you_id > 0:
				my_id = you_id
			var leader_id := int(msg.get("leader", 0))
			is_leader = (leader_id == my_id)
			is_host = false
			players_updated.emit()
			connected_to_lobby.emit()
		"room_error":
			var m := str(msg.get("message", "Error"))
			connection_error.emit(m)
			matchmaker_status.emit("ERROR: " + m)
		"kicked":
			var km := str(msg.get("message", "T'han expulsat de la sala"))
			current_room_code = ""
			current_room_name = ""
			lan_room_code = ""
			mm_room_code = ""
			players.clear()
			players_updated.emit()
			kicked.emit(km)
			connection_error.emit(km)
			matchmaker_status.emit(km)
		"match_start":
			current_match = msg.get("match", {})
			# assegurar claus int a players
			var mp: Dictionary = current_match.get("players", {})
			current_match["players"] = _normalize_players(mp)
			match_started.emit()
		"snapshot":
			var snap: Dictionary = msg.get("snap", {})
			last_snapshot = snap
			snapshot_received.emit(snap)
		"results":
			last_results = _normalize_results(msg.get("results", []))
			match_results.emit(last_results)
		"rooms_list":
			rooms = msg.get("rooms", [])
			rooms_updated.emit(rooms)


func _normalize_players(raw) -> Dictionary:
	var out: Dictionary = {}
	if typeof(raw) == TYPE_DICTIONARY:
		for k in raw.keys():
			var id := int(str(k))
			var info = raw[k]
			if typeof(info) == TYPE_DICTIONARY:
				out[id] = {"name": str(info.get("name", "PLAYER")), "color": _color_from(info.get("color"))}
	elif typeof(raw) == TYPE_ARRAY:
		for item in raw:
			if typeof(item) == TYPE_DICTIONARY:
				var id := int(item.get("id", 0))
				out[id] = {"name": str(item.get("name", "PLAYER")), "color": _color_from(item.get("color"))}
	return out


func _normalize_results(raw) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for item in raw:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var e: Dictionary = item.duplicate()
		e["id"] = int(e.get("id", 0))
		e["name"] = str(e.get("name", "???"))
		e["color"] = _color_from(e.get("color"))
		e["place"] = int(e.get("place", 0))
		e["reason"] = str(e.get("reason", ""))
		out.append(e)
	return out


func _color_from(v) -> Color:
	if typeof(v) == TYPE_COLOR:
		return v
	if typeof(v) == TYPE_STRING:
		return Color.html(v)
	if typeof(v) == TYPE_DICTIONARY:
		return Color(float(v.get("r", 1)), float(v.get("g", 1)), float(v.get("b", 1)), float(v.get("a", 1)))
	if typeof(v) == TYPE_ARRAY and v.size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]), float(v[3]) if v.size() > 3 else 1.0)
	return Color.WHITE


func _clean_name(p_name: String) -> String:
	var s := p_name.strip_edges().to_upper()
	if s.is_empty():
		s = "PLAYER"
	return s.substr(0, 16)


func reset_connection() -> void:
	_ws.close()
	_ws = WebSocketPeer.new()
	_ws_connected = false
	_ws_connecting = false
	players.clear()
	current_match.clear()
	last_results.clear()
	current_room_code = ""
	current_room_name = ""
	lan_room_code = ""
	mm_room_code = ""
	is_host = false
	is_leader = false
	my_id = 0
	_pending_create_room_name = ""
	_pending_join_code = ""


func leave_room() -> void:
	if _ws_connected and current_room_code != "":
		_send({"type": "leave_room"})
	current_room_code = ""
	current_room_name = ""
	players.clear()
	players_updated.emit()


func disconnect_from_server() -> void:
	reset_connection()


# --- API usada per la UI ---

func create_online_room(p_name: String, room_name: String) -> void:
	player_name = _clean_name(p_name)
	current_room_name = _clean_name(room_name)
	if not _ws_connected:
		_pending_create_room_name = current_room_name
		connect_to_game_server()
		return
	_send({"type": "create_room", "room_name": current_room_name, "name": player_name})


func join_online_room(p_name: String, code: String) -> void:
	player_name = _clean_name(p_name)
	var c := code.strip_edges().to_upper()
	if c == "":
		connection_error.emit("Codi de sala buit")
		return
	if not _ws_connected:
		_pending_join_code = c
		connect_to_game_server()
		return
	_send({"type": "join_room", "code": c, "name": player_name})


func host_game(p_name: String, _port: int) -> void:
	# Mode local/offline només per a bots.
	player_name = _clean_name(p_name)
	is_host = true
	is_leader = true
	my_id = 1
	players = {1: {"name": player_name, "color": COLORS[0]}}
	players_updated.emit()
	connected_to_lobby.emit()


func join_game(p_name: String, address: String, port: int) -> void:
	player_name = _clean_name(p_name)
	var url := address.strip_edges()
	if url.begins_with("ws://") or url.begins_with("wss://"):
		server_url = url
	else:
		server_url = "ws://%s:%d" % [url, port]
	connect_to_game_server()


func request_start_match() -> void:
	if _ws_connected and current_room_code != "":
		_send({"type": "start_match"})
		return
	# local (bots) - no s'usa normalment
	if not is_host or players.size() < 2:
		return
	current_match = {"players": players.duplicate(true), "host_id": 1}
	match_started.emit()


func kick_player(id: int) -> void:
	if _ws_connected and current_room_code != "":
		_send({"type": "kick", "id": id})


func start_bot_match(bot_count: int) -> void:
	bot_match_count = clampi(int(bot_count), 1, MAX_PLAYERS - 1)
	var pdata := {}
	pdata[1] = {"name": player_name, "color": COLORS[0], "bot": false}
	for i in range(bot_match_count):
		pdata[i + 2] = {
			"name": "BOT-%d" % (i + 1),
			"color": COLORS[(i + 1) % COLORS.size()],
			"bot": true,
		}
	current_match = {"players": pdata, "host_id": 1}
	players = pdata.duplicate(true)
	is_host = true
	is_leader = true
	my_id = 1
	match_started.emit()


func send_input(steer: float) -> void:
	if _ws_connected:
		_send({"type": "input", "steer": steer})


func report_results(p_results: Array) -> void:
	last_results = p_results
	match_results.emit(p_results)


# Compatibilitat
func register_room(_room_name: String, _game_port: int) -> void:
	pass
func unregister_room() -> void:
	pass
func start_lan_discovery() -> void:
	pass
func stop_lan_discovery() -> void:
	pass
func start_lan_broadcast(_room_name: String, _game_port: int) -> void:
	pass
func stop_lan_broadcast() -> void:
	pass
func connect_matchmaker(_address: String, _port: int) -> void:
	pass
func disconnect_matchmaker() -> void:
	pass
func request_rooms() -> void:
	if _ws_connected:
		_send({"type": "list_rooms"})
func request_join_room(code: String) -> void:
	join_online_room(player_name, code)
