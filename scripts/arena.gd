class_name Arena
extends Node2D

## Líimits de l'arena dins del viewport de 1280x720.
const LEFT: float = 48.0
const TOP: float = 48.0
const RIGHT: float = 1232.0
const BOTTOM: float = 672.0
const WIDTH: float = RIGHT - LEFT
const HEIGHT: float = BOTTOM - TOP

## Paleta neon.
const CYAN := Color(0.18, 0.94, 1.00)
const MAGENTA := Color(1.00, 0.22, 0.70)

var obstacles: Array[Rect2] = []
var _time: float = 0.0


static func get_obstacles() -> Array[Rect2]:
	return [
		Rect2(292, 188, 56, 56),
		Rect2(932, 188, 56, 56),
		Rect2(292, 476, 56, 56),
		Rect2(932, 476, 56, 56),
	]


func _init() -> void:
	obstacles = Arena.get_obstacles()
	z_index = -10
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func get_bounds() -> Rect2:
	return Rect2(LEFT, TOP, WIDTH, HEIGHT)


func _draw() -> void:
	_draw_backdrop()
	_draw_grid()
	_draw_emblem()
	_draw_obstacles()
	_draw_frame()


func _draw_backdrop() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.005, 0.008, 0.020))

	var center := Vector2(640, 360)
	for i in range(7):
		draw_circle(center, 500.0 - float(i) * 68.0, Color(0.02, 0.07, 0.14, 0.055))

	for i in range(5):
		draw_circle(Vector2(165, 95), 330.0 - float(i) * 60.0, Color(0.10, 0.02, 0.14, 0.05))

	for i in range(5):
		draw_circle(Vector2(1120, 625), 360.0 - float(i) * 65.0, Color(0.01, 0.09, 0.15, 0.05))


func _draw_grid() -> void:
	var x := LEFT
	var i := 0
	while x <= RIGHT:
		var a := 0.055 if i % 5 == 0 else 0.022
		draw_line(Vector2(x, TOP), Vector2(x, BOTTOM), Color(0.18, 0.80, 1.0, a), 1.0)
		i += 1
		x += 40.0

	var y := TOP
	i = 0
	while y <= BOTTOM:
		var a := 0.055 if i % 5 == 0 else 0.022
		draw_line(Vector2(LEFT, y), Vector2(RIGHT, y), Color(0.18, 0.80, 1.0, a), 1.0)
		i += 1
		y += 40.0


func _draw_emblem() -> void:
	var c := Vector2(640, 360)
	draw_arc(c, 170.0, 0.0, TAU, 64, Color(0.25, 0.90, 1.0, 0.06), 1.0, true)
	draw_arc(c, 124.0, 0.0, TAU, 64, Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.06), 1.0, true)

	var a := _time * 0.22
	draw_arc(c, 218.0, a, a + PI * 0.55, 48, Color(1.0, 0.25, 0.70, 0.11), 2.0, true)
	draw_arc(c, 218.0, a + PI, a + PI * 1.55, 48, Color(0.20, 0.90, 1.0, 0.11), 2.0, true)

	draw_line(c + Vector2(-280, 0), c + Vector2(-232, 0), Color(0.2, 0.9, 1.0, 0.18), 1.0, true)
	draw_line(c + Vector2(232, 0), c + Vector2(280, 0), Color(0.2, 0.9, 1.0, 0.18), 1.0, true)
	draw_line(c + Vector2(0, -240), c + Vector2(0, -200), Color(1.0, 0.25, 0.7, 0.18), 1.0, true)
	draw_line(c + Vector2(0, 200), c + Vector2(0, 240), Color(1.0, 0.25, 0.7, 0.18), 1.0, true)


func _draw_obstacles() -> void:
	for o in obstacles:
		draw_rect(o, Color(0.02, 0.05, 0.09, 0.96))
		draw_rect(o.grow(10.0), Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.035), false, 12.0)
		draw_rect(o.grow(4.0), Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.12), false, 5.0)
		draw_rect(o, Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.85), false, 2.0)
		draw_line(o.position + Vector2(9, 9), o.end - Vector2(9, 9), Color(1.0, 0.4, 0.8, 0.22), 1.0)
		draw_line(o.position + Vector2(o.size.x - 9, 9), o.position + Vector2(9, o.size.y - 9), Color(1.0, 0.4, 0.8, 0.22), 1.0)


func _draw_frame() -> void:
	var r := get_bounds()
	draw_rect(r.grow(20.0), Color(CYAN.r, CYAN.g, CYAN.b, 0.025), false, 20.0)
	draw_rect(r.grow(10.0), Color(CYAN.r, CYAN.g, CYAN.b, 0.06), false, 10.0)
	draw_rect(r, Color(CYAN.r, CYAN.g, CYAN.b, 0.85), false, 2.0)
	draw_rect(r.grow(-9.0), Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.16), false, 1.0)

	var len := 44.0
	var t := 4.0
	var mc := Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.9)
	draw_line(Vector2(LEFT, TOP), Vector2(LEFT + len, TOP), mc, t, true)
	draw_line(Vector2(LEFT, TOP), Vector2(LEFT, TOP + len), mc, t, true)
	draw_line(Vector2(RIGHT, TOP), Vector2(RIGHT - len, TOP), mc, t, true)
	draw_line(Vector2(RIGHT, TOP), Vector2(RIGHT, TOP + len), mc, t, true)
	draw_line(Vector2(LEFT, BOTTOM), Vector2(LEFT + len, BOTTOM), mc, t, true)
	draw_line(Vector2(LEFT, BOTTOM), Vector2(LEFT, BOTTOM - len), mc, t, true)
	draw_line(Vector2(RIGHT, BOTTOM), Vector2(RIGHT - len, BOTTOM), mc, t, true)
	draw_line(Vector2(RIGHT, BOTTOM), Vector2(RIGHT, BOTTOM - len), mc, t, true)
