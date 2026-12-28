class_name ConfirmBox
extends CanvasLayer
## A yes/no question above everything else. While it is open every other screen ignores the back button;
## back (or HAYIR) closes it and nothing else happens.

static var current: ConfirmBox
static var _closed_at := -1000

var yes_button: Button
var no_button: Button
var _yes := Callable()

## Asks once: a second call while the box is open does nothing.
static func ask(host: Node, title: String, note: String, yes: Callable, yes_text := "EVET", no_text := "HAYIR") -> void:
	if is_instance_valid(current) and not current.is_queued_for_deletion():
		return
	var b := ConfirmBox.new()
	current = b
	b._yes = yes
	host.add_child(b)
	b._fill(title, note, yes_text, no_text)

## True while a question is open, and for the rest of the press that closed it.
static func busy() -> bool:
	return (is_instance_valid(current) and not current.is_queued_for_deletion()) or Time.get_ticks_msec() - _closed_at < 120

func _init() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS

func _fill(title: String, note: String, yes_text: String, no_text: String) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.008, 0.012, 0.03, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.theme = UiTheme.theme()
	add_child(dim)
	UiTheme.full(dim)
	var p := Control.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(p)
	UiTheme.place(p, Vector2(0.5, 0.5), Vector2(-390, -165), Vector2(780, 330))
	p.draw.connect(func() -> void:
		UiTheme.slab(p, Rect2(0, 0, 780, 330), Color(0.035, 0.047, 0.085, 0.99), 0.06, UiTheme.LINE)
		UiTheme.slab(p, Rect2(20, 0, 300, 8), UiTheme.ACCENT, 0.5)
		UiTheme.text(p, Vector2(390, 98), title, 58, UiTheme.TEXT, UiTheme.font(true, true), 1)
		UiTheme.text(p, Vector2(390, 150), note, 28, UiTheme.MUTED, UiTheme.font(false, true), 1))
	no_button = UiTheme.button(no_text, close, "Primary", Vector2(320, 96))
	yes_button = UiTheme.button(yes_text, _accept, "Ghost", Vector2(320, 96))
	for b: Button in [no_button, yes_button]:
		b.add_theme_font_size_override("font_size", 42)
		p.add_child(b)
	UiTheme.place(yes_button, Vector2.ZERO, Vector2(56, 196), Vector2(320, 96))
	UiTheme.place(no_button, Vector2.ZERO, Vector2(404, 196), Vector2(320, 96))
	dim.modulate.a = 0.0
	dim.create_tween().tween_property(dim, "modulate:a", 1.0, 0.12)

func close() -> void:
	if is_queued_for_deletion():
		return
	_closed_at = Time.get_ticks_msec()
	if current == self:
		current = null
	queue_free()

func _accept() -> void:
	var c := _yes
	close()
	if c.is_valid():
		c.call()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		close.call_deferred()

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()
