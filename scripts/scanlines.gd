class_name Scanlines
extends Node2D

## Superfície CRT molt lleugera per sobre de tot el joc.

func _init() -> void:
	z_index = 100


func _draw() -> void:
	for y in range(0, 720, 4):
		draw_line(Vector2(0, y), Vector2(1280, y), Color(0.0, 0.0, 0.02, 0.13), 1.0)
