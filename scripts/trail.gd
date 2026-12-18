class_name Trail
extends Node2D

## Estela lluminosa. Es dibuixa amb capes per simular el glow
## sense dependre dels postprocessos del renderitzador de compatibilitat.

var color: Color
var points: PackedVector2Array = PackedVector2Array()

var _last: Vector2 = Vector2.ZERO
var _has_last: bool = false


func _init(p_color: Color) -> void:
	color = p_color
	z_index = 0


func add_point(p: Vector2) -> void:
	# Només descartem punts pràcticament idèntics. El servidor envia punts
	# aproximadament cada 8 píxels, però els girs poden reduir aquesta distància.
	if _has_last and p.distance_squared_to(_last) < 1.0:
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

	draw_polyline(points, Color(r, g, b, 0.06), 28.0, true)
	draw_polyline(points, Color(r, g, b, 0.28), 8.0, true)
