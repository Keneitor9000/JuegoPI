extends Node

## Singleton de xarxa (autoload "Net"). Gestiona ENet, la sala d'espera
## i els RPC globals de la partida.

const DEFAULT_PORT: int = 7777
const MAX_PLAYERS: int = 6

const COLORS := [
	Color(0.18, 0.94, 1.00), # cian
	Color(1.00, 0.22, 0.70), # magenta
	Color(0.40, 1.00, 0.48), # verd
	Color(1.00, 0.78, 0.20), # ambre
	Color(0.66, 0.48, 1.00), # violeta
	Color(1.00, 0.42, 0.22), # taronja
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

var player_name: String = "PLAYER"
var host_address: String = "127.0.0.1"
var host_port: int = DEFAULT_PORT
var players: Dictionary = {}      # id -> { "name": String, "color": Color }
var is_host: bool = false
var my_id: int = 0
var current_match: Dictionary = {}
var last_results: Array = []
var bot_match_count: int = 0

var mm_udp: PacketPeerUDP = null
var mm_address: String = "127.0.0.1"
var mm_port: int = 7778
var mm_room_name: String = ""
var mm_room_code: String = ""
var mm_game_port: int = DEFAULT_PORT
var mm_room_id: int = -1
var mm_room_registered: bool = false
var mm_heartbeat: float = 0.0
var rooms: Array = []
var pending_join: Dictionary = {}

const LAN_PORT: int = 7779
var lan_udp: PacketPeerUDP = null
var lan_broadcasting: bool = false
var lan_room_code: String = ""
var lan_room_name: String = ""
var lan_game_port: int = 0
var lan_broadcast_timer: float = 0.0
var lan_rooms: Dictionary = {}


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func reset_connection() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	players.clear()
	current_match.clear()
	last_results.clear()
	is_host = false
	my_id = 0


func host_game(p_name: String, port: int) -> void:
	reset_connection()
	player_name = _clean_name(p_name)
	host_address = "127.0.0.1"
	host_port = port
	is_host = true

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		connection_error.emit("No s'ha pogut obrir el port %d (codi %d)" % [port, err])
		return

	multiplayer.multiplayer_peer = peer
	my_id = multiplayer.get_unique_id()
	players[my_id] = {"name": player_name, "color": COLORS[0]}
	players_updated.emit()
	connected_to_lobby.emit()


func join_game(p_name: String, address: String, port: int) -> void:
	reset_connection()
	player_name = _clean_name(p_name)
	host_address = address
	host_port = port

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		connection_error.emit("No s'ha pogut crear el client (codi %d)" % err)
		return

	multiplayer.multiplayer_peer = peer


func leave_room() -> void:
	unregister_room()
	stop_lan_broadcast()
	stop_lan_discovery()
	disconnect_matchmaker()
	reset_connection()


func _clean_name(p_name: String) -> String:
	var s := p_name.strip_edges().to_upper()
	if s.is_empty():
		s = "PLAYER"
	return s.substr(0, 16)


func _on_connected_to_server() -> void:
	my_id = multiplayer.get_unique_id()
	rpc_id(1, "register_player", player_name)
	connected_to_lobby.emit()


func _on_connection_failed() -> void:
	reset_connection()
	connection_error.emit("No s'ha pogut connectar amb el servidor")


func _on_server_disconnected() -> void:
	players.clear()
	server_lost.emit()


func _on_peer_connected(_id: int) -> void:
	pass # L'altre extrem envia register_player.


func _on_peer_disconnected(id: int) -> void:
	if is_host and players.has(id):
		players.erase(id)
		players_updated.emit()
	peer_left.emit(id)


@rpc("any_peer", "call_local", "reliable")
func register_player(p_name: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if players.has(id) or players.size() >= MAX_PLAYERS:
		rpc_id(id, "room_rejected", "La sala està plena")
		return
	var index := players.size() % COLORS.size()
	var color: Color = COLORS[index]
	players[id] = {"name": _clean_name(p_name), "color": color}
	players_updated.emit()
	sync_players.rpc(players)


@rpc("call_remote", "reliable")
func room_rejected(message: String) -> void:
	connection_error.emit(message)


@rpc("call_local", "reliable")
func sync_players(p_players: Dictionary) -> void:
	players = p_players
	players_updated.emit()


func request_start_match() -> void:
	if not multiplayer.is_server() or players.size() < 2:
		return
	current_match = {
		"players": players.duplicate(true),
		"host_id": 1,
	}
	start_match_rpc.rpc(current_match)


func start_bot_match(bot_count: int) -> void:
	bot_match_count = clampi(int(bot_count), 1, 4)
	var pdata := {}
	pdata[1] = {"name": player_name, "color": COLORS[0], "bot": false}
	for i in range(1, bot_count + 1):
		pdata[i + 1] = {
			"name": "BOT-%d" % i,
			"color": COLORS[(i + 1) % COLORS.size()],
			"bot": true,
		}
	current_match = {
		"players": pdata,
		"host_id": 1,
	}
	start_match_rpc.rpc(current_match)


@rpc("call_local", "reliable")
func start_match_rpc(p_match: Dictionary) -> void:
	current_match = p_match
	match_started.emit()


func report_results(p_results: Array) -> void:
	if not multiplayer.is_server():
		return
	last_results = p_results
	results_rpc.rpc(p_results)


@rpc("call_local", "reliable")
func results_rpc(p_results: Array) -> void:
	last_results = p_results
	match_results.emit(p_results)


# --- Servidor de sales (punt de trobada UDP) ---

func connect_matchmaker(address: String, port: int) -> void:
	disconnect_matchmaker()
	mm_udp = PacketPeerUDP.new()
	var err := mm_udp.bind(0)
	var attempts := 0
	while err == OK and (mm_udp.get_local_port() < 49152 or mm_udp.get_local_port() == DEFAULT_PORT) and attempts < 20:
		mm_udp.close()
		mm_udp = PacketPeerUDP.new()
		err = mm_udp.bind(0)
		attempts += 1
	if err != OK:
		mm_udp = null
		matchmaker_status.emit("No s'ha pogut crear el socket UDP")
		return
	mm_udp.set_dest_address(address, port)
	mm_address = address
	mm_port = port
	_mm_send("HELLO|%s" % player_name)
	_mm_send("LIST")
	matchmaker_status.emit("Connectat al servidor de sales %s:%d" % [address, port])


func disconnect_matchmaker() -> void:
	mm_room_registered = false
	mm_room_id = -1
	rooms.clear()
	if mm_udp != null:
		mm_udp.close()
		mm_udp = null


func _mm_send(text: String) -> void:
	if mm_udp != null:
		mm_udp.put_packet(text.to_utf8_buffer())


func _process(_delta: float) -> void:
	if mm_udp != null:
		while mm_udp.get_available_packet_count() > 0:
			_mm_handle(mm_udp.get_packet().get_string_from_utf8().strip_edges())
		if mm_room_registered:
			mm_heartbeat += _delta
			if mm_heartbeat >= 5.0:
				mm_heartbeat = 0.0
				_mm_send("HOST|%s|%d" % [mm_room_name, mm_game_port])

	if lan_udp != null:
		while lan_udp.get_available_packet_count() > 0:
			var ip := lan_udp.get_packet_ip()
			var p := lan_udp.get_packet_port()
			var text := lan_udp.get_packet().get_string_from_utf8().strip_edges()
			_lan_handle(ip, p, text)
		_lan_cleanup()

		if lan_broadcasting:
			lan_broadcast_timer += _delta
			if lan_broadcast_timer >= 2.0:
				lan_broadcast_timer = 0.0
				_lan_broadcast()


func _mm_handle(text: String) -> void:
	var parts := text.split("|")
	if parts.is_empty():
		return
	match parts[0]:
		"ROOMS":
			rooms.clear()
			if parts.size() > 1 and not parts[1].is_empty():
				for item in parts[1].split(";"):
					var f := item.split(",")
					if f.size() >= 4:
						rooms.append({
							"code": f[0],
							"name": f[1],
							"ip": f[2],
							"port": int(f[3]),
						})
			rooms_updated.emit(rooms)
		"REGISTERED":
			if parts.size() > 1:
				mm_room_id = int(parts[1])
				mm_room_registered = true
				matchmaker_status.emit("Sala publicada (id %d)" % mm_room_id)
		"JOIN_OK":
			if parts.size() >= 3:
				pending_join = {
					"ip": parts[1],
					"port": int(parts[2]),
					"name": parts[3] if parts.size() > 3 else "HOST",
				}
				room_join_ready.emit(pending_join)
		"INCOMING":
			matchmaker_status.emit("Un jugador s'està unint a la sala")
		"ERROR":
			if parts.size() > 1:
				matchmaker_status.emit("ERROR: " + parts[1])


func request_rooms() -> void:
	_mm_send("LIST")


func register_room(room_name: String, game_port: int) -> void:
	mm_room_name = _clean_name(room_name)
	mm_game_port = game_port
	if lan_room_code != "":
		mm_room_code = lan_room_code
	else:
		mm_room_code = _gen_room_code()
	mm_heartbeat = 0.0
	_mm_send("HOST|%s|%d|%s" % [mm_room_code, game_port, mm_room_name])


func unregister_room() -> void:
	if mm_room_registered:
		_mm_send("LEAVE")
	mm_room_registered = false
	mm_room_id = -1


func request_join_room(code: String) -> void:
	_mm_send("JOIN|%s|%s" % [code, player_name])


func _gen_room_code() -> String:
	var chars := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var s := ""
	for i in range(6):
		s += chars[randi() % chars.length()]
	return s


# --- Descobriment de sales a la LAN (UDP broadcast) ---

func start_lan_discovery() -> void:
	if lan_udp != null:
		return
	lan_udp = PacketPeerUDP.new()
	if lan_udp.bind(LAN_PORT) != OK:
		lan_udp = null
		return
	lan_udp.set_broadcast_enabled(true)


func stop_lan_discovery() -> void:
	if lan_udp != null:
		lan_udp.close()
		lan_udp = null
	lan_rooms.clear()
	lan_rooms_updated.emit([])


func start_lan_broadcast(room_name: String, game_port: int) -> void:
	lan_room_name = _clean_name(room_name)
	lan_game_port = game_port
	if mm_room_code != "":
		lan_room_code = mm_room_code
	else:
		lan_room_code = _gen_room_code()
	lan_broadcasting = true
	lan_broadcast_timer = 0.0
	if lan_udp == null:
		start_lan_discovery()


func stop_lan_broadcast() -> void:
	lan_broadcasting = false


func _lan_broadcast() -> void:
	if lan_udp == null:
		return
	if lan_room_code == "":
		lan_room_code = _gen_room_code()
	var msg := "NEON|%s|%s|%d" % [lan_room_code, lan_room_name, lan_game_port]
	lan_udp.set_dest_address("255.255.255.255", LAN_PORT)
	lan_udp.put_packet(msg.to_utf8_buffer())


func _lan_handle(ip: String, _p: int, text: String) -> void:
	if not text.begins_with("NEON|"):
		return
	var parts := text.split("|")
	if parts.size() < 4:
		return
	var code := parts[1]
	var name := parts[2]
	var port := int(parts[3])
	var key := "%s:%d" % [ip, port]
	lan_rooms[key] = {
		"code": code,
		"name": name,
		"ip": ip,
		"port": port,
		"last": Time.get_ticks_msec(),
	}
	var arr: Array = []
	for k in lan_rooms.keys():
		var r: Dictionary = lan_rooms[k]
		arr.append({"code": r["code"], "name": r["name"], "ip": r["ip"], "port": r["port"], "lan": true})
	lan_rooms_updated.emit(arr)


func _lan_cleanup() -> void:
	var now := Time.get_ticks_msec()
	var changed := false
	for key in lan_rooms.keys():
		if now - int(lan_rooms[key]["last"]) > 6000:
			lan_rooms.erase(key)
			changed = true
	if changed:
		var arr: Array = []
		for k in lan_rooms.keys():
			var r: Dictionary = lan_rooms[k]
			arr.append({"code": r["code"], "name": r["name"], "ip": r["ip"], "port": r["port"], "lan": true})
		lan_rooms_updated.emit(arr)
