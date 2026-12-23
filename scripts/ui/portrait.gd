class_name UiPortrait
extends Control
## A driver's bust for dialogues and boss cards: the car team's HelmetPortrait when it exists,
## otherwise a flat drawing of a helmeted man in a closed racing suit.

const REAL := "res://scripts/car/helmet_portrait.gd"

var helmet := Color.WHITE
var suit := Color(0.16, 0.18, 0.26)
var accent := UiTheme.ACCENT
var real: Control
var _talk := false
var _t := 0.0
var _flip := false

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func setup(look: Dictionary, mirrored := false) -> void:
	helmet = look.helmet
	suit = look.suit
	accent = look.accent
	_flip = mirrored
	if real == null and ResourceLoader.exists(REAL):
		var s: Script = load(REAL)
		if s and s.can_instantiate():
			real = s.new()
			real.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(real)
			UiTheme.full(real)
	if real and real.has_method("setup"):
		real.call("setup", helmet, suit, accent, int(look.get("style", 0)))
	queue_redraw()

func talk(on: bool) -> void:
	_talk = on
	if real and real.has_method("talk"):
		real.call("talk", on)

func _process(dt: float) -> void:
	if real == null and is_visible_in_tree():
		_t += dt
		queue_redraw()

func _draw() -> void:
	if real:
		return
	var w := size.x
	var h := size.y
	var bob := sin(_t * (9.0 if _talk else 2.0)) * h * (0.008 if _talk else 0.005)
	if _flip:
		draw_set_transform(Vector2(w, 0), 0.0, Vector2(-1, 1))
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.04, h), Vector2(w * 0.14, h * 0.74), Vector2(w * 0.36, h * 0.62),
		Vector2(w * 0.68, h * 0.62), Vector2(w * 0.9, h * 0.76), Vector2(w * 0.97, h)]), suit)
	draw_line(Vector2(w * 0.52, h * 0.66), Vector2(w * 0.54, h), Color(0, 0, 0, 0.4), 4.0, true)
	draw_line(Vector2(w * 0.2, h * 0.78), Vector2(w * 0.32, h), accent, w * 0.06, true)
	draw_rect(Rect2(w * 0.38, h * 0.58, w * 0.28, h * 0.08), suit.lightened(0.12))
	UiTheme.helmet(self, Vector2(w * 0.5, h * 0.34 + bob), minf(w * 0.34, h * 0.3), helmet, accent)
