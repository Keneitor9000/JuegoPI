class_name Trail
extends Node2D

## Estela lluminosa. Es dibuixa amb diverses capes per simular el glow
## sense dependre dels postprocessos del renderizador de compatibilitat.

var color: Color
var points: PackedVector2Array = PackedVector2Array()

var _last: Vector2 = Vector2.ZERO
var _has_last: bool = false


func _init(p_color: Color) -> void:
	color = p_color
	z_index = 0


func add_point(p: Vector2) -> void:
	if _has_last and p.distance_squared_to(_last) < 25.0:
		return
	points.append(p)
	_last = p
	_has_last = true
	queue_redraw()


func clear() -> void:
	points = PackedVector2Array()
	_has_last = false
	queue_redraw()


func _draw() -> void:
	if points.size() < 2:
		return

	var r := color.r
	var g := color.g
	var b := color.b

	draw_polyline(points, Color(r, g, b, 0.045), 34.0, true)
	draw_polyline(points, Color(r, g, b, 0.10), 18.0, true)
	draw_polyline(points, Color(r, g, b, 0.28), 9.0, true)
	draw_polyline(points, Color(r, g, b, 0.95), 4.0, true)
	draw_polyline(points, Color(1.0, 1.0, 1.0, 0.55), 1.4, true)
