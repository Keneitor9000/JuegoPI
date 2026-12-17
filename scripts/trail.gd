class_name Trail
extends Node2D

## Estela lluminosa. Es dibuixa amb capes per simular el glow
## sense dependre dels postprocessos del renderizador de compatibilitat.

var color: Color
var points: PackedVector2Array = PackedVector2Array()

var _last: Vector2 = Vector2.ZERO
var _has_last: bool = false
var _dirty: bool = false


func _init(p_color: Color) -> void:
	color = p_color
	z_index = 0
	set_process(true)


func _process(_delta: float) -> void:
	if _dirty:
		_dirty = false
		queue_redraw()


func add_point(p: Vector2) -> void:
	if _has_last and p.distance_squared_to(_last) < 64.0:
		return
	points.append(p)
	_last = p
	_has_last = true
	_dirty = true


func clear() -> void:
	points = PackedVector2Array()
	_has_last = false
	_dirty = false
	queue_redraw()


func _draw() -> void:
	if points.size() < 2:
		return

	var r := color.r
	var g := color.g
	var b := color.b

	draw_polyline(points, Color(r, g, b, 0.06), 28.0, true)
	draw_polyline(points, Color(r, g, b, 0.28), 8.0, true)
