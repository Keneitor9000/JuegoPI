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

var player_name: String = "PLAYER"
var host_address: String = "127.0.0.1"
var host_port: int = DEFAULT_PORT
var players: Dictionary = {}      # id -> { "name": String, "color": Color }
var is_host: bool = false
var my_id: int = 0
var current_match: Dictionary = {}
var last_results: Array = []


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
