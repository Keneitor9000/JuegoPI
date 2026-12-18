class_name Arena
extends Node2D

## Mapes i límits de l'arena dins del viewport de 1280x720.

const CYAN := Color(0.18, 0.94, 1.00)
const MAGENTA := Color(1.00, 0.22, 0.70)

const MAPS := {
	"classic": {
		"name": "CLASSIC",
		"bounds": Rect2(48, 48, 1184, 624),
		"obstacles": [
			Rect2(292, 188, 56, 56),
			Rect2(932, 188, 56, 56),
			Rect2(292, 476, 56, 56),
			Rect2(932, 476, 56, 56),
		],
	},
	"open": {
		"name": "OPEN",
		"bounds": Rect2(28, 28, 1224, 664),
		"obstacles": [],
	},
	"pillars": {
		"name": "PILLARS",
		"bounds": Rect2(48, 48, 1184, 624),
		"obstacles": [
			Rect2(320, 170, 48, 48),
			Rect2(612, 170, 56, 56),
			Rect2(912, 170, 48, 48),
			Rect2(320, 502, 48, 48),
			Rect2(612, 494, 56, 56),
			Rect2(912, 502, 48, 48),
			Rect2(612, 332, 56, 56),
		],
	},
	"corridor": {
		"name": "CORRIDOR",
		"bounds": Rect2(48, 48, 1184, 624),
		"obstacles": [
			Rect2(260, 120, 60, 180),
			Rect2(260, 420, 60, 180),
			Rect2(960, 120, 60, 180),
			Rect2(960, 420, 60, 180),
			Rect2(560, 300, 160, 48),
		],
	},
}

const MAP_ORDER := ["classic", "open", "pillars", "corridor"]
const DEFAULT_MAP := "classic"

# Compatibilitat amb codi antic
const LEFT: float = 48.0
const TOP: float = 48.0
const RIGHT: float = 1232.0
const BOTTOM: float = 672.0
const WIDTH: float = RIGHT - LEFT
const HEIGHT: float = BOTTOM - TOP

var map_id: String = DEFAULT_MAP
var obstacles: Array[Rect2] = []
var _bounds: Rect2 = Rect2(48, 48, 1184, 624)


static func normalize_map_id(id: String) -> String:
	if MAPS.has(id):
		return id
	return DEFAULT_MAP


static func get_map_name(id: String) -> String:
	var mid := normalize_map_id(id)
	return str(MAPS[mid]["name"])


static func get_obstacles(id: String = DEFAULT_MAP) -> Array[Rect2]:
	var mid := normalize_map_id(id)
	var src: Array = MAPS[mid]["obstacles"]
	var out: Array[Rect2] = []
	for o in src:
		out.append(o)
	return out


static func get_bounds_for(id: String = DEFAULT_MAP) -> Rect2:
	var mid := normalize_map_id(id)
	return MAPS[mid]["bounds"]


func _init(p_map_id: String = DEFAULT_MAP) -> void:
	map_id = normalize_map_id(p_map_id)
	obstacles = Arena.get_obstacles(map_id)
	_bounds = Arena.get_bounds_for(map_id)
	z_index = -10


func get_bounds() -> Rect2:
	return _bounds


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
	var b := _bounds
	var x := b.position.x
	var i := 0
	while x <= b.end.x:
		var a := 0.055 if i % 5 == 0 else 0.022
		draw_line(Vector2(x, b.position.y), Vector2(x, b.end.y), Color(0.18, 0.80, 1.0, a), 1.0)
		i += 1
		x += 40.0

	var y := b.position.y
	i = 0
	while y <= b.end.y:
		var a := 0.055 if i % 5 == 0 else 0.022
		draw_line(Vector2(b.position.x, y), Vector2(b.end.x, y), Color(0.18, 0.80, 1.0, a), 1.0)
		i += 1
		y += 40.0


func _draw_emblem() -> void:
	var c := Vector2(640, 360)
	draw_arc(c, 170.0, 0.0, TAU, 64, Color(0.25, 0.90, 1.0, 0.06), 1.0, true)
	draw_arc(c, 124.0, 0.0, TAU, 64, Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.06), 1.0, true)

	draw_arc(c, 218.0, 0.0, PI * 0.55, 48, Color(1.0, 0.25, 0.70, 0.11), 2.0, true)
	draw_arc(c, 218.0, PI, PI * 1.55, 48, Color(0.20, 0.90, 1.0, 0.11), 2.0, true)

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
	var r := _bounds
	draw_rect(r.grow(20.0), Color(CYAN.r, CYAN.g, CYAN.b, 0.025), false, 20.0)
	draw_rect(r.grow(10.0), Color(CYAN.r, CYAN.g, CYAN.b, 0.06), false, 10.0)
	draw_rect(r, Color(CYAN.r, CYAN.g, CYAN.b, 0.85), false, 2.0)
	draw_rect(r.grow(-9.0), Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.16), false, 1.0)

	var l := 44.0
	var t := 4.0
	var mc := Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.9)
	var left := r.position.x
	var top := r.position.y
	var right := r.end.x
	var bottom := r.end.y
	draw_line(Vector2(left, top), Vector2(left + l, top), mc, t, true)
	draw_line(Vector2(left, top), Vector2(left, top + l), mc, t, true)
	draw_line(Vector2(right, top), Vector2(right - l, top), mc, t, true)
	draw_line(Vector2(right, top), Vector2(right, top + l), mc, t, true)
	draw_line(Vector2(left, bottom), Vector2(left + l, bottom), mc, t, true)
	draw_line(Vector2(left, bottom), Vector2(left, bottom - l), mc, t, true)
	draw_line(Vector2(right, bottom), Vector2(right - l, bottom), mc, t, true)
	draw_line(Vector2(right, bottom), Vector2(right, bottom - l), mc, t, true)
