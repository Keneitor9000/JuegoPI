extends Node2D

## Controlador de la partida base: arena, moto, estela i HUD.

const FONT_TITLE := "res://assets/fonts/Orbitron.ttf"
const FONT_UI := "res://assets/fonts/Rajdhani-SemiBold.ttf"

const PLAYER_COLOR := Color(0.18, 0.94, 1.0)

var arena: Arena
var trail: Trail
var bike: Bike
var effects: Node2D

var title_font: Font
var ui_font: Font

var phase: String = "countdown"
var phase_timer: float = 0.0
var phase_text: String = ""

var deaths: int = 0
var message_label: Label
var status_label: Label
var deaths_label: Label


func _ready() -> void:
	randomize()
	title_font = load(FONT_TITLE)
	ui_font = load(FONT_UI)

	arena = Arena.new()
	add_child(arena)

	trail = Trail.new(PLAYER_COLOR)
	add_child(trail)

	effects = Node2D.new()
	effects.z_index = 10
	add_child(effects)

	bike = Bike.new()
	add_child(bike)
	bike.setup(PLAYER_COLOR, trail, arena, [trail])
	bike.crashed.connect(_on_bike_crashed)

	_build_hud()

	var scan_layer := CanvasLayer.new()
	scan_layer.layer = 1
	add_child(scan_layer)
	scan_layer.add_child(Scanlines.new())

	_enter_phase("countdown", 2.0, "SYSTEM READY")


func _process(delta: float) -> void:
	if phase == "playing":
		return

	if Input.is_key_pressed(KEY_SPACE):
		_skip_phase()
		return

	if phase_timer > 0.0:
		phase_timer -= delta
		var secs: int = maxi(int(ceil(phase_timer)), 0)
		message_label.text = "%s  //  %d" % [phase_text, secs]
		if phase_timer <= 0.0:
			_advance_phase()


func _enter_phase(p_phase: String, p_time: float, p_text: String) -> void:
	phase = p_phase
	phase_timer = p_time
	phase_text = p_text
	bike.frozen = (p_phase != "playing")
	message_label.text = p_text
	message_label.visible = (p_phase != "playing")


func _advance_phase() -> void:
	if phase == "dead":
		_reboot_bike()
		_enter_phase("countdown", 1.2, "SYSTEM READY")
	else:
		_enter_phase("playing", 0.0, "")


func _skip_phase() -> void:
	if phase == "dead":
		_reboot_bike()
	_enter_phase("playing", 0.0, "")


func _reboot_bike() -> void:
	bike.reset(Vector2(640, 360), Vector2.RIGHT)
	status_label.text = "● ONLINE"
	status_label.add_theme_color_override("font_color", Color(0.35, 1.0, 0.65))


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 2
	add_child(hud)

	var title := _make_label("NEON RIDERS", Vector2(62, 22), 34, Color(0.35, 0.96, 1.0), title_font)
	title.add_theme_constant_override("outline_size", 8)
	title.add_theme_color_override("font_outline_color", Color(0.0, 0.22, 0.32, 0.6))
	hud.add_child(title)

	hud.add_child(_make_label("LIGHT CYCLE // ARENA PROTOCOL", Vector2(64, 66), 15, Color(1.0, 0.35, 0.75, 0.9), ui_font))

	hud.add_child(_make_label("PLAYER 01", Vector2(1088, 24), 20, Color(0.35, 0.95, 1.0), title_font))
	status_label = _make_label("● ONLINE", Vector2(1088, 56), 17, Color(0.35, 1.0, 0.65), ui_font)
	hud.add_child(status_label)
	deaths_label = _make_label("REBOOT 00", Vector2(1088, 80), 15, Color(0.55, 0.75, 0.9, 0.7), ui_font)
	hud.add_child(deaths_label)

	var controls := _make_label("A / LEFT  GIRAR ESQUERRA     D / RIGHT  GIRAR DRETA     SPACE  SALTAR ESPERA", Vector2(0, 674), 17, Color(0.45, 0.85, 1.0, 0.75), ui_font)
	controls.custom_minimum_size = Vector2(1280, 26)
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(controls)

	hud.add_child(_make_label("v0.1  //  BASE BUILD", Vector2(62, 690), 12, Color(0.4, 0.6, 0.8, 0.5), ui_font))

	message_label = _make_label("", Vector2(0, 300), 30, Color(1.0, 0.30, 0.68), title_font)
	message_label.custom_minimum_size = Vector2(1280, 50)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.visible = false
	hud.add_child(message_label)


func _make_label(text: String, pos: Vector2, size: int, color: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	if font != null:
		l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color(0.0, 0.01, 0.03, 0.95))
	return l


func _on_bike_crashed() -> void:
	effects.add_child(Explosion.new(bike.position, bike.color))
	deaths += 1

	status_label.text = "● OFFLINE"
	status_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.40))
	deaths_label.text = "REBOOT %02d" % deaths
	_enter_phase("dead", 1.3, "SIGNAL LOST  //  REBOOTING")
