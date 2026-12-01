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

var player_name: String = "PLAYER"
var host_address: String = "127.0.0.1"
var host_port: int = DEFAULT_PORT
var players: Dictionary = {}      # id -> { "name": String, "color": Color }
var is_host: bool = false
var my_id: int = 0
var current_match: Dictionary = {}
var last_results: Array = []

var mm_udp: PacketPeerUDP = null
var mm_address: String = "127.0.0.1"
var mm_port: int = 7778
var mm_room_name: String = ""
var mm_game_port: int = DEFAULT_PORT
var mm_room_id: int = -1
var mm_room_registered: bool = false
var mm_heartbeat: float = 0.0
var rooms: Array = []
var pending_join: Dictionary = {}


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
	if mm_udp == null:
		return
	while mm_udp.get_available_packet_count() > 0:
		_mm_handle(mm_udp.get_packet().get_string_from_utf8().strip_edges())

	if mm_room_registered:
		mm_heartbeat += _delta
		if mm_heartbeat >= 5.0:
			mm_heartbeat = 0.0
			_mm_send("HOST|%s|%d" % [mm_room_name, mm_game_port])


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
							"id": int(f[0]),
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
	mm_heartbeat = 0.0
	_mm_send("HOST|%s|%d" % [mm_room_name, game_port])


func unregister_room() -> void:
	if mm_room_registered:
		_mm_send("LEAVE")
	mm_room_registered = false
	mm_room_id = -1


func request_join_room(id: int) -> void:
	_mm_send("JOIN|%d|%s" % [id, player_name])
