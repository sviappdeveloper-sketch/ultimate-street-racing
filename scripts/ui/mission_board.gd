class_name MissionBoard
extends Control
## Chase night with a target: what to do, how far, how long, and an arrow along the road.

var mission: CityMission
var _clock := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(520, 92)

func _process(dt: float) -> void:
	visible = mission != null and mission.active
	_clock -= dt
	if visible and _clock <= 0.0:
		_clock = 1.0 / 20.0
		queue_redraw()

func _draw() -> void:
	if mission == null or not mission.active:
		return
	var f := UiTheme.font(true, true)
	var num := UiTheme.font(true, true, true)
	var hurry := mission.time_left < 11.0
	var col := UiTheme.ACCENT if mission.kind == "yaris" or mission.stage == 0 else UiTheme.GOOD
	UiTheme.slab(self, Rect2(0, 0, 520, 92), UiTheme.PANEL)
	UiTheme.slab(self, Rect2(0, 0, 96, 92), col)
	# the arrow points along the road to take, seen from behind the car
	var c := mission.player
	var to := mission.next_point(clampf(26.0 + c.vel.length() * 0.7, 30.0, 85.0)) - c.pos
	var a := wrapf(atan2(-to.x, -to.z) - c.yaw, -PI, PI)
	var o := Vector2(48, 46)
	var t := Transform2D(-a, o)
	draw_colored_polygon(t * PackedVector2Array([Vector2(0, -32), Vector2(26, 6), Vector2(9, 6), Vector2(9, 30), Vector2(-9, 30), Vector2(-9, 6), Vector2(-26, 6)]), UiTheme.INK)
	UiTheme.text(self, Vector2(112, 36), mission.text(), 30, UiTheme.TEXT, f)
	var d := mission.distance()
	var dt := "%d m" % (roundi(d / 10.0) * 10) if d < 1000.0 else ("%.1f km" % (d / 1000.0)).replace(".", ",")
	UiTheme.text(self, Vector2(112, 78), dt, 34, col, num)
	if mission.kind == "yaris":
		UiTheme.text(self, Vector2(262, 78), "SIRA %s" % mission.standings_text(), 32, UiTheme.TEXT, num)
	elif mission.hold() > 0.0:
		draw_rect(Rect2(250, 62, 110, 12), Color(1, 1, 1, 0.18))
		draw_rect(Rect2(250, 62, 110 * mission.hold(), 12), UiTheme.GOOD)
	var s := maxi(0, int(ceil(mission.time_left)))
	var blink := hurry and int(Time.get_ticks_msec() / 250) % 2 == 0
	UiTheme.text(self, Vector2(500, 68), "%d:%02d" % [s / 60, s % 60], 56, UiTheme.COP_RED if blink else UiTheme.TEXT, num, 2)
