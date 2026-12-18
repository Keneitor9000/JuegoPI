
class_name MatchSim
extends RefCounted

## Simulacio autoritativa del servidor.
## IA competitiva amb prediccio, supervivencia,
## intercepcio i avaluacio del territori.

const SPEED: float = 320.0
const TURN: float = 6.0
const HIT_RADIUS: float = 6.0

# ==================================================
# CONFIGURACIO BOT AI
# ==================================================

const BOT_LOOKAHEAD: float = 320.0
const BOT_SAMPLE_DISTANCE: float = 20.0

const BOT_RAY_DISTANCE: float = 140.0
const BOT_RAY_STEP: float = 28.0

const BOT_ATTACK_WEIGHT: float = 85.0
const BOT_OPEN_WEIGHT: float = 0.16
const BOT_DIRECTION_WEIGHT: float = 25.0
const BOT_TURN_PENALTY: float = 3.0

const BOT_PLAYER_DANGER_RADIUS: float = 100.0
const BOT_INTERCEPT_DISTANCE: float = 260.0

const BOT_TARGET_MAX_DISTANCE: float = 900.0


# ==================================================
# VARIABLES
# ==================================================

var players: Array = []
var elimination_order: Array = []
var bounds: Rect2
var obstacles: Array[Rect2] = []

var _pending_points: Dictionary = {}
var _pending_deaths: Array = []


# ==================================================
# CONFIGURACIO DE PARTIDA
# ==================================================

func setup(match_data: Dictionary) -> void:
	var map_id := Arena.normalize_map_id(str(match_data.get("map_id", Arena.DEFAULT_MAP)))
	bounds = Arena.get_bounds_for(map_id)
	obstacles = Arena.get_obstacles(map_id)

	players.clear()
	elimination_order.clear()
	_pending_points.clear()
	_pending_deaths.clear()

	var pdata: Dictionary = match_data.get("players", {})
	var ids: Array = pdata.keys()
	ids.sort()

	var n := ids.size()

	var center := bounds.position + bounds.size * 0.5
	var radius := 170.0 if n < 5 else 205.0

	for i in range(n):
		var id: int = ids[i]
		var info: Dictionary = pdata[id]

		var a := (
			TAU * float(i) / float(maxi(n, 1))
			- PI * 0.5
		)

		var pos := center + Vector2.from_angle(a) * radius
		var dir := Vector2.from_angle(a + PI * 0.5)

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

		# Enviar tambÃ© el punt inicial al primer snapshot perquÃ¨ els clients
		# puguin comenÃ§ar a construir la mateixa estela que el servidor.
		_pending_points[id] = [pos]


# ==================================================
# SIMULACIO PRINCIPAL
# ==================================================

func tick(delta: float, inputs: Dictionary) -> void:
	for p in players:
		if not p["alive"]:
			continue

		var steer: float = 0.0

		if bool(p.get("bot", false)):
			steer = bot_steer(p, delta)
		else:
			steer = clampf(
				float(inputs.get(p["id"], 0.0)),
				-1.0,
				1.0
			)

		if steer != 0.0:
			var dir: Vector2 = p["dir"]

			p["dir"] = dir.rotated(
				steer * TURN * delta
			).normalized()

		var pos: Vector2 = p["pos"]
		var dir2: Vector2 = p["dir"]

		pos += dir2 * SPEED * delta
		p["pos"] = pos

		p["since"] = float(p["since"]) + SPEED * delta

		if float(p["since"]) >= 8.0:
			p["since"] = 0.0

			var id: int = p["id"]

			if not _pending_points.has(id):
				_pending_points[id] = []

			_pending_points[id].append(pos)

			var tr: PackedVector2Array = p["trail"]
			tr.append(pos)

			p["trail"] = tr

	# Les colÂ·lisions es comproven desprÃ©s de moure tothom.
	for p in players:
		if not p["alive"]:
			continue

		if _check(p):
			_kill(p, "XOC")


# ==================================================
# COL.LISIONS
# ==================================================

func _check(p: Dictionary) -> bool:
	return _safe_for(
		p["pos"],
		p["id"],
		p["trail"]
	)


func _safe_for(
	pos: Vector2,
	self_id: int,
	my_trail: PackedVector2Array
) -> bool:

	var r := HIT_RADIUS

	# Limits de l'arena.
	if pos.x < bounds.position.x + r:
		return true

	if pos.x > bounds.end.x - r:
		return true

	if pos.y < bounds.position.y + r:
		return true

	if pos.y > bounds.end.y - r:
		return true

	# Obstacles.
	for o in obstacles:
		if o.grow(r).has_point(pos):
			return true

	# Esteles de tots els jugadors.
	for other in players:
		var tr: PackedVector2Array = other["trail"]

		if _hits_trail(
			pos,
			tr,
			other["id"] == self_id
		):
			return true

	return false


# ==================================================
# BOT AI - MOTOR PRINCIPAL
# ==================================================

func bot_steer(p: Dictionary, delta: float) -> float:

	var pos: Vector2 = p["pos"]
	var base: Vector2 = p["dir"]
	var pid: int = p["id"]
	var my_trail: PackedVector2Array = p["trail"]

	var best_steer := 0.0
	var best_score := -INF

	# 7 opcions de moviment (menys cost CPU).
	var candidates := [
		-1.0,
		-0.66,
		-0.33,
		0.0,
		0.33,
		0.66,
		1.0
	]

	# Busquem el millor rival.
	var target_data := _bot_find_target(p)

	var has_target := not target_data.is_empty()

	# Agressivitat adaptativa.
	var opponents := maxi(alive_count() - 1, 1)

	var aggression := clampf(
		1.0 - float(opponents - 1) * 0.13,
		0.45,
		1.0
	)

	for candidate in candidates:

		var steer: float = candidate

		var direction := base
		var current_pos := pos

		var distance := 0.0
		var collision := false

		var attack_score := 0.0
		var player_danger := 0.0

		var max_steps := int(
			BOT_LOOKAHEAD / BOT_SAMPLE_DISTANCE
		)

		# ------------------------------------------
		# SIMULACIO DE LA TRAJECTORIA
		# ------------------------------------------

		for i in range(max_steps):

			var step_time := (
				BOT_SAMPLE_DISTANCE / SPEED
			)

			var turn_amount := (
				steer * TURN * step_time
			)

			direction = direction.rotated(
				turn_amount
			).normalized()

			current_pos += (
				direction * BOT_SAMPLE_DISTANCE
			)

			distance += BOT_SAMPLE_DISTANCE

			var elapsed := distance / SPEED

			# Comprovem les esteles i els obstacles.
			if _safe_for(current_pos, pid, my_trail):
				collision = true
				break

			# --------------------------------------
			# PERILL DELS ALTRES JUGADORS
			# --------------------------------------

			if i % 2 == 0:
				var danger := _bot_player_danger(
					current_pos,
					p["id"],
					elapsed
				)

				player_danger += danger

			# --------------------------------------
			# PREDICCIO D'INTERCEPCIO
			# --------------------------------------

			if has_target and i % 4 == 0:

				var predicted_target: Vector2 = (
					target_data["pos"]
					+ target_data["dir"]
					* SPEED
					* elapsed
				)

				var target_distance := (
					current_pos.distance_to(
						predicted_target
					)
				)

				if target_distance < BOT_INTERCEPT_DISTANCE:

					var proximity := 1.0 - clampf(
						target_distance
						/ BOT_INTERCEPT_DISTANCE,
						0.0,
						1.0
					)

					attack_score = maxf(
						attack_score,
						proximity
					)

		# ------------------------------------------
		# PUNTUACIO DE SUPERVIVENCIA
		# ------------------------------------------

		var score := distance

		if collision:
			score -= 10000.0

		# ------------------------------------------
		# PUNTUACIO D'ATAC
		# ------------------------------------------

		if has_target and not collision:

			score += (
				attack_score
				* BOT_ATTACK_WEIGHT
				* aggression
			)

			# Afavorim trajectories que apunten
			# cap a la zona futura del rival.
			var target_direction: Vector2 = (target_data["pos"] - current_pos).normalized()

			var alignment := maxf(
				direction.dot(target_direction),
				0.0
			)

			score += (
				alignment
				* BOT_DIRECTION_WEIGHT
				* aggression
			)

		# ------------------------------------------
		# PENALITZACIO DE PERILL
		# ------------------------------------------

		score -= player_danger * 0.12

		# ------------------------------------------
		# AVALUACIO DEL TERRITORI
		# ------------------------------------------

		if not collision:

			var space_score := _bot_space_score(
				current_pos,
				direction,
				pid,
				my_trail
			)

			score += (
				space_score * BOT_OPEN_WEIGHT
			)

		# ------------------------------------------
		# PENALITZACIO DE GIRS
		# ------------------------------------------

		score -= (
			absf(steer) * BOT_TURN_PENALTY
		)

		if absf(steer) < 0.01:
			score += 2.0

		# Seleccionem la millor trajectoria.
		if score > best_score:
			best_score = score
			best_steer = steer

	return best_steer


# ==================================================
# SELECCIO DEL RIVAL
# ==================================================

func _bot_find_target(p: Dictionary) -> Dictionary:

	var my_pos: Vector2 = p["pos"]
	var my_dir: Vector2 = p["dir"]

	var best_score := -INF
	var best_target: Dictionary = {}

	for other in players:

		if not other["alive"]:
			continue

		if other["id"] == p["id"]:
			continue

		var other_pos: Vector2 = other["pos"]
		var other_dir: Vector2 = other["dir"]

		var distance := my_pos.distance_to(other_pos)

		if distance > BOT_TARGET_MAX_DISTANCE:
			continue

		var to_target := (
			other_pos - my_pos
		).normalized()

		var alignment := my_dir.dot(to_target)

		# Els rivals propers i situats davant
		# tenen prioritat.
		var score := (
			900.0 / (distance + 100.0)
			+ alignment * 0.25
		)

		if score > best_score:

			best_score = score

			var prediction_time := clampf(
				distance / SPEED * 0.45,
				0.0,
				0.8
			)

			var predicted_pos := (
				other_pos
				+ other_dir
				* SPEED
				* prediction_time
			)

			best_target = {
				"id": other["id"],
				"pos": predicted_pos,
				"dir": other_dir,
				"distance": distance
			}

	return best_target


# ==================================================
# PREDICCIO DE PERILL DELS RIVALS
# ==================================================

func _bot_player_danger(
	pos: Vector2,
	self_id: int,
	elapsed: float
) -> float:

	var danger := 0.0

	for other in players:

		if not other["alive"]:
			continue

		if other["id"] == self_id:
			continue

		var other_pos: Vector2 = other["pos"]
		var other_dir: Vector2 = other["dir"]

		# Prediccio lineal de la posicio del rival.
		var predicted_pos := (
			other_pos
			+ other_dir * SPEED * elapsed
		)

		var distance := pos.distance_to(
			predicted_pos
		)

		if distance < BOT_PLAYER_DANGER_RADIUS:

			var risk := 1.0 - clampf(
				distance / BOT_PLAYER_DANGER_RADIUS,
				0.0,
				1.0
			)

			danger += risk

	return danger


# ==================================================
# DETECCIO D'ESPAI LLIURE
# ==================================================

func _bot_ray_clearance(
	pos: Vector2,
	direction: Vector2,
	pid: int,
	my_trail: PackedVector2Array
) -> float:

	var distance := 0.0

	while distance < BOT_RAY_DISTANCE:

		distance += BOT_RAY_STEP

		var test_pos := (
			pos + direction * distance
		)

		if _safe_for(test_pos, pid, my_trail):
			return distance

	return BOT_RAY_DISTANCE


# ==================================================
# AVALUACIO DEL TERRITORI
# ==================================================

func _bot_space_score(
	pos: Vector2,
	direction: Vector2,
	pid: int,
	my_trail: PackedVector2Array
) -> float:

	var total := 0.0
	var minimum := INF

	# Analitzem quatre direccions (menys cost CPU).
	for i in range(4):

		var angle := TAU * float(i) / 4.0

		var ray_dir := direction.rotated(
			angle
		)

		var clearance := _bot_ray_clearance(
			pos,
			ray_dir,
			pid,
			my_trail
		)

		total += clearance

		minimum = minf(
			minimum,
			clearance
		)

	var average := total / 4.0

	# Premiem zones amb espai general
	# i sortides alternatives.
	return average + minimum * 0.8


# ==================================================
# COL.LISIONS AMB ESTELES
# ==================================================

func _hits_trail(
	pos: Vector2,
	pts: PackedVector2Array,
	is_own: bool
) -> bool:

	var n := pts.size()

	if n < 2:
		return false

	# No comprovem el darrer segment de la propia estela.
	var limit := n - 1 if is_own else n

	var i := 0

	while i < limit - 1:

		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]

		var r := HIT_RADIUS

		# Comprovacio rapida del rectangle del segment.
		if pos.x < minf(a.x, b.x) - r \
		or pos.x > maxf(a.x, b.x) + r \
		or pos.y < minf(a.y, b.y) - r \
		or pos.y > maxf(a.y, b.y) + r:

			i += 1
			continue

		var ab := b - a
		var len2 := ab.length_squared()
		var d := 999.0

		if len2 < 0.0001:

			d = pos.distance_to(a)

		else:

			var k := clampf(
				(pos - a).dot(ab) / len2,
				0.0,
				1.0
			)

			d = pos.distance_to(
				a + ab * k
			)

		if d < r:
			return true

		i += 1

	return false


# ==================================================
# ELIMINACIONS
# ==================================================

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
			_kill(p, "DESCONNEXIÃ“")


func alive_count() -> int:

	var c := 0

	for p in players:

		if p["alive"]:
			c += 1

	return c


# ==================================================
# SNAPSHOTS
# ==================================================

func get_snapshot(clear_pending: bool = true) -> Dictionary:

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

	if clear_pending:
		_pending_points.clear()
		_pending_deaths.clear()

	return snap


# ==================================================
# RESULTATS
# ==================================================

func get_results() -> Array:

	var winner_id := -1

	for p in players:

		if p["alive"]:
			winner_id = p["id"]

	var order: Array = elimination_order.duplicate()

	if winner_id == -1 and not order.is_empty():

		# Tots han xocat al mateix tick.
		winner_id = int(
			order[order.size() - 1]
		)

		order.pop_back()

	var results: Array = []

	# Primer el guanyador.
	results.append(
		_make_entry(winner_id, 1)
	)

	var place := 2

	# Despres els eliminats en ordre invers.
	for i in range(order.size() - 1, -1, -1):

		results.append(
			_make_entry(
				int(order[i]),
				place
			)
		)

		place += 1

	return results


func _make_entry(
	id: int,
	place: int
) -> Dictionary:

	for p in players:

		if p["id"] == id:

			return {
				"id": id,
				"name": p["name"],
				"color": p["color"],
				"place": place,
				"reason": p["reason"],
			}

	return {
		"id": id,
		"name": "???",
		"color": Color.WHITE,
		"place": place,
		"reason": ""
	}

