class_name DialogueBox
extends Control
## Story talk over the current screen: a helmeted speaker, typewriter text, tap to go on, ATLA.

signal finished

## The speakers the player is (story, fugitive, policeman): they sit on the left.
const PLAYER_NAMES := ["arda", "emre", "yalcin", "Sen", "sen"]
const CPS := 55.0

var lines: Array = []
var at := -1
var _shown := 0.0
var _portrait: UiPortrait
var _box: Control
var _text: Label
var _tag: Control
var _look := {}
var _left := false
var _done := false

static func make(l: Array) -> DialogueBox:
	var d := DialogueBox.new()
	d.lines = l
	return d

func _ready() -> void:
	theme = UiTheme.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	UiTheme.full(self)
	var dim := ColorRect.new()
	dim.color = Color(0.008, 0.012, 0.03, 0.9)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE      # taps belong to the box itself
	add_child(dim)
	UiTheme.full(dim)
	var safe := UiTheme.safe_root(self)
	var stage := Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(stage)
	UiTheme.place(stage, Vector2(0.5, 1), Vector2(-700, -640), Vector2(1400, 620))
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_box)
	UiTheme.place(_box, Vector2.ZERO, Vector2(0, 360), Vector2(1400, 260))
	_box.draw.connect(func() -> void:
		UiTheme.slab(_box, Rect2(0, 0, 1400, 260), Color(0.045, 0.058, 0.1, 0.98), 0.08, UiTheme.LINE)
		UiTheme.slab(_box, Rect2(0, 0, 40, 260), UiTheme.ACCENT, 0.08)
		UiTheme.text(_box, Vector2(1340, 234), "%d/%d   devam için dokun" % [at + 1, lines.size()], 26, UiTheme.MUTED, UiTheme.font(false, true), 2))
	_portrait = UiPortrait.new()
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_portrait)
	_tag = Control.new()
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_tag)
	_tag.draw.connect(func() -> void:
		var f := UiTheme.font(true, true)
		var name: String = _look.get("name", "")
		var w := UiTheme.text_width(name, 44, f) + 70.0
		var x := 0.0 if _left else _tag.size.x - w
		UiTheme.slab(_tag, Rect2(x, 0, w, 62), UiTheme.ACCENT)
		UiTheme.text(_tag, Vector2(x + w * 0.5, 46), name, 44, UiTheme.INK, f, 1, false))
	_text = UiTheme.label("", 40, UiTheme.TEXT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	stage.add_child(_text)
	var skip := UiTheme.button("ATLA", finish, "Ghost", Vector2(220, 84))
	safe.add_child(skip)
	UiTheme.place(skip, Vector2(1, 0), Vector2(-250, 24), Vector2(220, 84))
	if lines.is_empty():
		finish.call_deferred()
	else:
		_next()

func _next() -> void:
	if at + 1 >= lines.size():
		finish()
		return
	at += 1
	var l: Dictionary = lines[at]
	var who := str(l.get("who", ""))
	_look = UiCareer.cast(who)
	_left = who in PLAYER_NAMES
	_portrait.setup(_look, not _left)
	UiTheme.place(_portrait, Vector2.ZERO, Vector2(30 if _left else 1070, 30), Vector2(300, 340))
	UiTheme.place(_tag, Vector2.ZERO, Vector2(360 if _left else 440, 330), Vector2(600, 62))
	_text.text = str(l.get("text", ""))
	_text.visible_characters = 0
	_shown = 0.0
	UiTheme.place(_text, Vector2.ZERO, Vector2(90, 416), Vector2(1220, 150))
	_portrait.talk(true)
	_box.queue_redraw()
	_tag.queue_redraw()

func typing() -> bool:
	return _text.visible_characters >= 0 and _text.visible_characters < _text.text.length()

## A tap: first shows the whole line, then moves on.
func advance() -> void:
	if _done:
		return
	if typing():
		_text.visible_characters = -1
		_portrait.talk(false)
	else:
		_next()

func finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
	queue_free()

func _process(dt: float) -> void:
	if not typing():
		return
	_shown += dt * CPS
	_text.visible_characters = int(_shown)
	if not typing():
		_portrait.talk(false)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		advance()
