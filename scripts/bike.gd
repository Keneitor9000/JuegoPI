class_name Bike
extends Node2D

## Moto de llum. Es mou contínuament i només pot girar a dreta o esquerra.

signal crashed

@export var speed: float = 320.0
@export var turn_speed: float = 6.0

const HIT_RADIUS: float = 6.0

var color: Color = Color(0.18, 0.94, 1.0)
var direction: Vector2 = Vector2.RIGHT
var alive: bool = true
var frozen: bool = false
var simulated_by_network: bool = false
var steer_input: float = 0.0
var player_controlled: bool = true

var trail: Trail = null
var arena: Arena = null
var all_trails: Array = []

var _since_point: float = 0.0
var _time: float = 0.0


func _init() -> void:
	z_index = 2
	set_physics_process(true)


func setup(p_color: Color, p_trail: Trail, p_arena: Arena, p_all_trails: Array) -> void:
	color = p_color
	trail = p_trail
	arena = p_arena
	all_trails = p_all_trails
	reset(Vector2(640, 360), Vector2.RIGHT)


func setup_network(p_color: Color) -> void:
	color = p_color
	player_controlled = false
	simulated_by_network = true
	alive = true
	visible = true


func set_visual_state(p_pos: Vector2, p_angle: float, p_alive: bool) -> void:
	position = p_pos
	rotation = p_angle
	alive = p_alive
	visible = p_alive


func reset(p_pos: Vector2, p_dir: Vector2) -> void:
	position = p_pos
	direction = p_dir.normalized()
	rotation = direction.angle()
	alive = true
	visible = true
	steer_input = 0.0
	_since_point = 0.0
	if trail != null:
		trail.clear()
		trail.add_point(position)
	queue_redraw()


func _physics_process(delta: float) -> void:
	_time += delta
	if not alive or frozen or simulated_by_network:
		return

	if player_controlled:
		steer_input = 0.0
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
			steer_input -= 1.0
		if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
			steer_input += 1.0
		var joy := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		if absf(joy) > 0.25:
			steer_input = joy

	if steer_input != 0.0:
		direction = direction.rotated(steer_input * turn_speed * delta).normalized()

	position += direction * speed * delta
	rotation = direction.angle()

	_since_point += speed * delta
	if _since_point >= 5.0:
		_since_point = 0.0
		trail.add_point(position)

	if _check_collision():
		_die()


func _check_collision() -> bool:
	var b := arena.get_bounds()
	var r := HIT_RADIUS
	if position.x < b.position.x + r or position.x > b.end.x - r:
		return true
	if position.y < b.position.y + r or position.y > b.end.y - r:
		return true

	for o in arena.obstacles:
		if o.grow(r).has_point(position):
			return true

	for t in all_trails:
		if _hits_trail(t, t == trail):
			return true

	return false


func _hits_trail(t: Trail, is_own: bool) -> bool:
	var pts := t.points
	var n := pts.size()
	if n < 4:
		return false

	# Els últims punts de la pròpia estela encara estan "sota" la moto.
	var skip := 5 if is_own else 0
	var limit := n - skip
	var i := 0
	while i < limit - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var r := HIT_RADIUS

		if position.x < minf(a.x, b.x) - r or position.x > maxf(a.x, b.x) + r \
			or position.y < minf(a.y, b.y) - r or position.y > maxf(a.y, b.y) + r:
			i += 1
			continue

		var ab := b - a
		var len2 := ab.length_squared()
		var d := 999.0
		if len2 < 0.0001:
			d = position.distance_to(a)
		else:
			var k := clampf((position - a).dot(ab) / len2, 0.0, 1.0)
			d = position.distance_to(a + ab * k)

		if d < r:
			return true
		i += 1

	return false


func _die() -> void:
	if not alive:
		return
	alive = false
	visible = false
	crashed.emit()


func _draw() -> void:
	var r := color.r
	var g := color.g
	var b := color.b

	# Brillo del motor con parpadeo.
	var flick := 0.85 + sin(_time * 22.0) * 0.15
	draw_circle(Vector2(-17, 0), 16.0 * flick, Color(r, g, b, 0.10))
	draw_circle(Vector2(-17, 0), 8.0 * flick, Color(r, g, b, 0.28))
	draw_circle(Vector2(-19, 0), 3.5, Color(1.0, 1.0, 1.0, 0.85))

	# Silueta de la moto (apuntant a +X).
	var body := PackedVector2Array([
		Vector2(22, 0),
		Vector2(8, -6),
		Vector2(-8, -6),
		Vector2(-15, -3),
		Vector2(-15, 3),
		Vector2(-8, 6),
		Vector2(8, 6),
	])
	var outline := PackedVector2Array(body)
	outline.append(body[0])

	draw_polyline(outline, Color(r, g, b, 0.10), 16.0, true)
	draw_polyline(outline, Color(r, g, b, 0.25), 8.0, true)
	draw_polyline(outline, Color(r, g, b, 0.95), 2.4, true)
	draw_colored_polygon(body, Color(r * 0.10, g * 0.12, b * 0.20, 0.92))

	# Cabina / pilot.
	var canopy := PackedVector2Array([
		Vector2(10, 0),
		Vector2(2, -3.5),
		Vector2(-6, -3),
		Vector2(-6, 3),
		Vector2(2, 3.5),
	])
	var canopy_outline := PackedVector2Array(canopy)
	canopy_outline.append(canopy[0])
	draw_colored_polygon(canopy, Color(r * 0.5, g * 0.55, b * 0.7, 0.55))
	draw_polyline(canopy_outline, Color(1.0, 1.0, 1.0, 0.5), 1.0, true)

	# Aletas laterals i far.
	draw_line(Vector2(-2, -6), Vector2(-9, -9), Color(r, g, b, 0.7), 1.5, true)
	draw_line(Vector2(-2, 6), Vector2(-9, 9), Color(r, g, b, 0.7), 1.5, true)
	draw_circle(Vector2(20, 0), 5.0, Color(r, g, b, 0.25))
	draw_circle(Vector2(21, 0), 2.0, Color(1.0, 1.0, 1.0, 1.0))
