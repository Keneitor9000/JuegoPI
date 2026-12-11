class_name MatchSim
extends RefCounted

## Simulació autoritativa del servidor. Totes les motos, esteles i col·lisions
## es resolen aquí; els clients només reben instantànies.

const SPEED: float = 320.0
const TURN: float = 6.0
const HIT_RADIUS: float = 6.0
const BOT_LOOKAHEAD: float = 96.0

var players: Array = []
var elimination_order: Array = []
var bounds: Rect2
var obstacles: Array[Rect2] = []

var _pending_points: Dictionary = {}
var _pending_deaths: Array = []


func setup(match_data: Dictionary) -> void:
	bounds = Rect2(Arena.LEFT, Arena.TOP, Arena.WIDTH, Arena.HEIGHT)
	obstacles = Arena.get_obstacles()
	players.clear()
	elimination_order.clear()
	_pending_points.clear()
	_pending_deaths.clear()

	var pdata: Dictionary = match_data.get("players", {})
	var ids: Array = pdata.keys()
	ids.sort()
	var n := ids.size()
	var center := Vector2(640, 360)
	var radius := 170.0 if n < 5 else 205.0

	for i in range(n):
		var id: int = ids[i]
		var info: Dictionary = pdata[id]
		var a := TAU * float(i) / float(maxi(n, 1)) - PI * 0.5
		var pos := center + Vector2.from_angle(a) * radius
		var dir := snap_quarter(Vector2.from_angle(a + PI * 0.5))
		players.append({
			"id": id,
			"name": info.get("name", "PLAYER"),
			"color": info.get("color", Color.CYAN),
			"pos": pos,
			"dir": dir,
			"alive": true,
			"reason": "",
			"bot": info.get("bot", false),
			"trail": PackedVector2Array([pos]),
			"since": 0.0,
		})


func tick(delta: float, inputs: Dictionary) -> void:
	for p in players:
		if not p["alive"]:
			continue
		var steer: float = 0.0
		if bool(p.get("bot", false)):
			steer = bot_steer(p, delta)
		else:
			steer = clampf(float(inputs.get(p["id"], 0.0)), -1.0, 1.0)
		if steer != 0.0:
			var dir: Vector2 = p["dir"]
			p["dir"] = snap_quarter(dir.rotated(steer * TURN * delta))
		var pos: Vector2 = p["pos"]
		var dir2: Vector2 = p["dir"]
		pos += dir2 * SPEED * delta
		p["pos"] = pos

		p["since"] = float(p["since"]) + SPEED * delta
		if float(p["since"]) >= 5.0:
			p["since"] = 0.0
			var id: int = p["id"]
			if not _pending_points.has(id):
				_pending_points[id] = []
			_pending_points[id].append(pos)
			var tr: PackedVector2Array = p["trail"]
			tr.append(pos)
			p["trail"] = tr

	# Les col·lisions es comproben després de moure tothom.
	for p in players:
		if not p["alive"]:
			continue
		if _check(p):
			_kill(p, "XOC")


func _check(p: Dictionary) -> bool:
	return _safe_for(p["pos"], p["id"], p["trail"])


func _safe_for(pos: Vector2, self_id: int, my_trail: PackedVector2Array) -> bool:
	var r := HIT_RADIUS
	if pos.x < bounds.position.x + r or pos.x > bounds.end.x - r:
		return true
	if pos.y < bounds.position.y + r or pos.y > bounds.end.y - r:
		return true
	for o in obstacles:
		if o.grow(r).has_point(pos):
			return true
	# Les esteles romanen letals després de l'eliminació del seu propietari.
	for other in players:
		var tr: PackedVector2Array = other["trail"]
		if _hits_trail(pos, tr, other["id"] == self_id):
			return true
	return false


func snap_quarter(d: Vector2) -> Vector2:
	var a: float = d.angle()
	var turns: int = round(a / (PI / 2.0))
	var na: float = turns * PI / 2.0
	return Vector2(cos(na), sin(na))


func bot_steer(p: Dictionary, delta: float) -> float:
	var pos: Vector2 = p["pos"]
	var base: Vector2 = p["dir"]

	# Objectiu per bot: una meta diferent per conduir cap a una zona lliure.
	var meta_ang := float(p["id"]) * TAU * 2.3
	var target: Vector2 = pos + base * 900.0 + Vector2(cos(meta_ang) * 260.0, sin(meta_ang) * 260.0)
	var to_t: Vector2 = target - pos
	var desired: Vector2 = to_t.normalized()
	var diff: float = absf(atan2(desired.y, desired.x) - atan2(base.y, base.x))
	if diff > PI:
		diff = TAU - diff
	var best_steer := clampf(diff / TURN, -1.0, 1.0)
	var best_run := -1.0
	var cands := [-1.0, -0.5, -0.25, 0.0, 0.25, 0.5, 1.0]
	for steer in cands:
		var nd: Vector2 = snap_quarter(base.rotated(steer * TURN * delta))
		# Mirada proactiva: recorrem la trajectòria de cada opció i agafem la
		# que manté la trajectòria lliure per davant (lookahead).
		var run := 0.0
		while run <= BOT_LOOKAHEAD:
			if _safe_for(pos + nd * run, p["id"], p["trail"]):
				break
			run += SPEED * delta
		if run > best_run:
			best_run = run
			best_steer = steer
	return best_steer


func _hits_trail(pos: Vector2, pts: PackedVector2Array, is_own: bool) -> bool:
	var n := pts.size()
	if n < 4:
		return false
	# Per la pròpia estela no comprovem el darrer segment (acaba a la posició
	# actual) per evitar autocol·lisió; per a les altres sí que cal tota.
	var limit := n - 1 if is_own else n
	var i := 0
	while i < limit - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var r := HIT_RADIUS
		if pos.x < minf(a.x, b.x) - r or pos.x > maxf(a.x, b.x) + r \
			or pos.y < minf(a.y, b.y) - r or pos.y > maxf(a.y, b.y) + r:
			i += 1
			continue
		var ab := b - a
		var len2 := ab.length_squared()
		var d := 999.0
		if len2 < 0.0001:
			d = pos.distance_to(a)
		else:
			var k := clampf((pos - a).dot(ab) / len2, 0.0, 1.0)
			d = pos.distance_to(a + ab * k)
		if d < r:
			return true
		i += 1
	return false


func _kill(p: Dictionary, reason: String) -> void:
	if not p["alive"]:
		return
	p["alive"] = false
	p["reason"] = reason
	var id: int = p["id"]
	elimination_order.append(id)
	_pending_deaths.append({
		"id": id,
		"pos": p["pos"],
		"color": p["color"],
		"name": p["name"],
		"reason": reason,
	})


func kill_disconnected(id: int) -> void:
	for p in players:
		if p["id"] == id:
			_kill(p, "DESCONNEXIÓ")


func alive_count() -> int:
	var c := 0
	for p in players:
		if p["alive"]:
			c += 1
	return c


func get_snapshot() -> Dictionary:
	var states: Array = []
	for p in players:
		var dir: Vector2 = p["dir"]
		var pos: Vector2 = p["pos"]
		states.append({
			"id": p["id"],
			"x": pos.x,
			"y": pos.y,
			"a": dir.angle(),
			"alive": p["alive"],
		})
	var snap := {
		"states": states,
		"points": _pending_points.duplicate(true),
		"deaths": _pending_deaths.duplicate(true),
	}
	_pending_points.clear()
	_pending_deaths.clear()
	return snap


func get_results() -> Array:
	var winner_id := -1
	for p in players:
		if p["alive"]:
			winner_id = p["id"]

	var order: Array = elimination_order.duplicate()
	if winner_id == -1 and not order.is_empty():
		# Tots han xocat al mateix tick: guanya l'últim eliminat.
		winner_id = int(order[order.size() - 1])
		order.pop_back()

	var results: Array = []
	# Primer el guanyador, després els eliminats en ordre invers (últim eliminat = 2n).
	results.append(_make_entry(winner_id, 1))
	var place := 2
	for i in range(order.size() - 1, -1, -1):
		results.append(_make_entry(int(order[i]), place))
		place += 1
	return results


func _make_entry(id: int, place: int) -> Dictionary:
	for p in players:
		if p["id"] == id:
			return {
				"id": id,
				"name": p["name"],
				"color": p["color"],
				"place": place,
				"reason": p["reason"],
			}
	return {"id": id, "name": "???", "color": Color.WHITE, "place": place, "reason": ""}
