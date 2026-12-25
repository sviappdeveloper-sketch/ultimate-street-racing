class_name UiScreen
extends Control
## A full-screen menu page: dimmed backdrop, a fixed 1400x690 stage kept in the middle of the
## safe area, a GERİ button top-left and a title. Subclasses fill `stage` in build().

signal closed

const STAGE := Vector2(1400, 690)

var stage: Control
var title := ""
var dim_alpha := 0.93
var dim_color := Color(0.012, 0.018, 0.042)
var accent := UiTheme.ACCENT

func _ready() -> void:
	theme = UiTheme.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	UiTheme.full(self)
	var dim := ColorRect.new()
	dim.color = Color(dim_color, dim_alpha)
	add_child(dim)
	UiTheme.full(dim)
	var safe := UiTheme.safe_root(self)
	stage = Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(stage)
	UiTheme.place(stage, Vector2(0.5, 0.5), -STAGE * 0.5, STAGE)
	build()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.14)

func build() -> void:
	pass

## Android back: true when the press was used inside this page.
func handle_back() -> bool:
	return false

## The GERİ button. It asks the page first, so it always does what Android back does.
func press_back() -> void:
	if not handle_back():
		closed.emit()

func header(text: String) -> void:
	title = text
	button("GERİ", press_back, "Ghost", Rect2(0, 0, 200, 76), 36)
	painted(Rect2(232, 0, 620, 76), func(c: Control) -> void:
		UiTheme.slab(c, Rect2(0, 8, 14, 60), accent)
		UiTheme.text(c, Vector2(34, 62), title, 58, UiTheme.TEXT, UiTheme.font(true, true)))

func add(c: Control, r: Rect2, parent: Control = null) -> Control:
	(parent if parent else stage).add_child(c)
	UiTheme.place(c, Vector2.ZERO, r.position, r.size)
	return c

func painted(r: Rect2, painter: Callable, parent: Control = null) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add(c, r, parent)
	c.draw.connect(painter.bind(c))
	return c

func button(text: String, cb: Callable, variation: String, r: Rect2, font_size := 36, parent: Control = null) -> Button:
	var b := UiTheme.button(text, cb, variation, r.size)
	b.add_theme_font_size_override("font_size", font_size)
	add(b, r, parent)
	return b

## Money and driver level, shown wherever something is bought or won.
static func paint_wallet(c: Control) -> void:
	var f := UiTheme.font(true, true, true)
	var w := c.size.x
	UiTheme.slab(c, Rect2(0, 0, w, c.size.y), UiTheme.PANEL, 0.14)
	var lv := Game.level()
	UiTheme.slab(c, Rect2(w - 92, 0, 92, c.size.y), Color(1, 1, 1, 0.08), 0.14)
	UiTheme.text(c, Vector2(w - 50, 26), "SEVİYE", 19, UiTheme.MUTED, UiTheme.font(false, true), 1)
	UiTheme.text(c, Vector2(w - 54, 62), str(lv), 40, UiTheme.TEXT, f, 1)
	var from := xp_at(lv)
	var part := clampf(float(Game.xp - from) / maxf(xp_at(lv + 1) - from, 1), 0.0, 1.0)
	c.draw_rect(Rect2(w - 82, c.size.y - 7, 68, 4), Color(1, 1, 1, 0.16))
	c.draw_rect(Rect2(w - 82, c.size.y - 7, 68.0 * part, 4), UiTheme.ACCENT)
	UiTheme.coin(c, Vector2(38, c.size.y * 0.5), 17.0)
	UiTheme.text(c, Vector2(66, c.size.y * 0.5 + 14), "SINIRSIZ" if Game.is_admin() else UiTheme.num(Game.money), 40, UiTheme.TEXT, f)

static func xp_at(level: int) -> int:
	var k := (level - 1) * 400 + 300
	return (k * k - 90000) / 800
