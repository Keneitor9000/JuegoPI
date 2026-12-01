extends Node

## Servidor de sales molt lleuger. Només fa de punt de trobada: rep la IP
## pública de l'amfitrió i la dona als clients. No simula res del joc.
##
## Executar:
##   Godot --headless --path <projecte> res://scenes/LobbyServer.tscn -- --port 7778

const ROOM_TIMEOUT_MS: int = 25000
const CLIENT_TIMEOUT_MS: int = 25000

var udp: PacketPeerUDP = null
var port: int = 7778
var rooms: Dictionary = {}
var clients: Dictionary = {}
var next_room_id: int = 1


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="):
			port = int(arg.substr(7))
	udp = PacketPeerUDP.new()
	var err := udp.bind(port)
	if err != OK:
		push_error("No s'ha pogut escoltar el port UDP %d" % port)
		get_tree().quit()
		return
	print("=== NEON RIDERS LOBBY SERVER ===")
	print("Escoltant UDP %d" % port)


func _process(_delta: float) -> void:
	while udp.get_available_packet_count() > 0:
		var ip := udp.get_packet_ip()
		var p := udp.get_packet_port()
		var text := udp.get_packet().get_string_from_utf8().strip_edges()
		_handle(ip, p, text)
	_cleanup()


func _send(ip: String, p: int, text: String) -> void:
	udp.set_dest_address(ip, p)
	udp.put_packet(text.to_utf8_buffer())


func _touch(ip: String, p: int, text: String) -> void:
	var key := "%s:%d" % [ip, p]
	var now := Time.get_ticks_msec()
	if not clients.has(key):
		clients[key] = {"ip": ip, "port": p, "name": "PLAYER", "last": now}
	else:
		clients[key]["last"] = now
	if text.begins_with("HELLO|"):
		clients[key]["name"] = _sanitize(text.substr(6))


func _sanitize(s: String) -> String:
	return s.strip_edges().substr(0, 24).replace("|", " ").replace(",", " ").replace(";", " ")


func _handle(ip: String, p: int, text: String) -> void:
	_touch(ip, p, text)
	var parts := text.split("|")
	if parts.is_empty():
		return
	match parts[0]:
		"HELLO":
			_send(ip, p, "OK")
		"LIST":
			_send_list(ip, p)
		"HOST":
			_register(ip, p, parts)
		"JOIN":
			_join(ip, p, parts)
		"LEAVE":
			_leave(ip, p)
		"PING":
			pass


func _register(ip: String, p: int, parts: Array) -> void:
	var code := ""
	var game_port := 7777
	var room_name := "SALA"
	if parts.size() > 1:
		code = _sanitize(parts[1]).to_upper().substr(0, 8)
	if parts.size() > 2:
		game_port = int(parts[2])
	if parts.size() > 3:
		room_name = _sanitize(parts[3])
	if code.is_empty():
		code = _gen_code()

	# Si el codi ja existeix, generem-ne un de nou.
	while rooms.has(code):
		code = _gen_code()

	var existing_code := ""
	for c in rooms.keys():
		var r: Dictionary = rooms[c]
		if r["ip"] == ip and r["control_port"] == p:
			existing_code = c
			break
	if existing_code != "":
		rooms.erase(existing_code)

	rooms[code] = {
		"name": room_name,
		"ip": ip,
		"port": game_port,
		"control_port": p,
		"last": Time.get_ticks_msec(),
	}
	_send(ip, p, "REGISTERED|%s" % code)
	print("Sala registrada: %s (%s:%d) codi=%s" % [room_name, ip, game_port, code])


func _gen_code() -> String:
	var chars := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var s := ""
	for i in range(6):
		s += chars[randi() % chars.length()]
	return s


func _leave(ip: String, p: int) -> void:
	for id in rooms.keys():
		var r: Dictionary = rooms[id]
		if r["ip"] == ip and r["control_port"] == p:
			rooms.erase(id)
			print("Sala eliminada: id=%d" % id)


func _send_list(ip: String, p: int) -> void:
	var items: Array = []
	for code in rooms.keys():
		var r: Dictionary = rooms[code]
		items.append("%s,%s,%s,%d" % [code, r["name"], r["ip"], r["port"]])
	_send(ip, p, "ROOMS|" + ";".join(items))


func _join(ip: String, p: int, parts: Array) -> void:
	if parts.size() < 2:
		return
	var code := _sanitize(parts[1]).to_upper()
	if not rooms.has(code):
		_send(ip, p, "ERROR|Sala no trobada")
		return
	var r: Dictionary = rooms[code]
	var who := "PLAYER"
	if parts.size() > 2:
		who = _sanitize(parts[2])
	_send(ip, p, "JOIN_OK|%s|%d|%s" % [r["ip"], r["port"], r["name"]])
	_send(str(r["ip"]), int(r["control_port"]), "INCOMING|%s|%d|%s" % [ip, p, who])
	print("%s s'uneix a la sala %s" % [who, code])


func _cleanup() -> void:
	var now := Time.get_ticks_msec()
	for id in rooms.keys():
		if now - int(rooms[id]["last"]) > ROOM_TIMEOUT_MS:
			rooms.erase(id)
	for key in clients.keys():
		if now - int(clients[key]["last"]) > CLIENT_TIMEOUT_MS:
			clients.erase(key)
