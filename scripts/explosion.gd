class_name Explosion
extends Node2D

## Explosió procedural quan una moto xoca.

var color: Color
var age: float = 0.0
var life: float = 0.95
var sparks: Array[Dictionary] = []


func _init(p_pos: Vector2, p_color: Color) -> void:
	position = p_pos
	color = p_color
	z_index = 12
	for i in range(34):
		var a := randf() * TAU
		var s := randf_range(70.0, 300.0)
		sparks.append({
			"pos": Vector2.ZERO,
			"vel": Vector2.from_angle(a) * s,
			"life": randf_range(0.35, 0.9),
		})
	set_process(true)


func _process(delta: float) -> void:
	age += delta
	for s in sparks:
		var p: Vector2 = s["pos"]
		var v: Vector2 = s["vel"]
		var l: float = s["life"]
		p += v * delta
		v *= 0.93
		l -= delta
		s["pos"] = p
		s["vel"] = v
		s["life"] = l

	if age >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := clampf(age / life, 0.0, 1.0)
	var r := color.r
	var g := color.g
	var b := color.b

	draw_circle(Vector2.ZERO, 26.0 * (1.0 - t), Color(r, g, b, 0.18 * (1.0 - t)))
	draw_arc(Vector2.ZERO, 6.0 + t * 90.0, 0.0, TAU, 56, Color(r, g, b, 0.9 * (1.0 - t)), 3.0, true)
	draw_arc(Vector2.ZERO, 3.0 + t * 55.0, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.7 * (1.0 - t)), 1.5, true)

	for s in sparks:
		var l: float = s["life"]
		if l <= 0.0:
			continue
		var p: Vector2 = s["pos"]
		var v: Vector2 = s["vel"]
		draw_line(p, p - v * 0.02, Color(r, g, b, clampf(l, 0.0, 1.0)), 2.0, true)
		draw_circle(p, 2.0, Color(1.0, 1.0, 1.0, clampf(l * 1.4, 0.0, 1.0)))
