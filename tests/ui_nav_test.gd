extends Node
## Walks every screen and back again, once with the on-screen button and once with Android back.
## godot --headless --path . res://tests/ui_nav_test.tscn            (fake Career)
## godot --headless --path . res://tests/ui_nav_test.tscn -- real    (the Career autoload)

const FakeCareer := preload("res://tests/ui_fake_career.gd")
const FakeNet := preload("res://tests/ui_fake_net.gd")
const KEEP := ["money", "xp", "car_id", "owned", "ability", "story", "chase", "seen", "paint", "first_run"]

var fails := 0
var checks := 0
var menu: MainMenu
var started: Array = []       # every start_race payload
var mp: MultiplayerScreen
var quits := 0                # Android back presses the hub did not use

func _ready() -> void:
	var saved: Dictionary = Game.settings.duplicate()
	var saved_race: Dictionary = Game.race_opts.duplicate()
	var keep := {}
	for k in KEEP:
		var v: Variant = Game.get(k)
		keep[k] = v.duplicate(true) if v is Dictionary else v
	Game.settings.merge(Game.DEFAULTS, true)
	Game.first_run = false
	Game.money = 100000
	Game.story = {}
	Game.chase = {}
	Game.seen = {}
	if not "real" in OS.get_cmdline_user_args():
		FakeCareer.install(get_tree())
	await _frames(2)

	await _first_run()
	await _open_menu()
	_ok("nothing to close on the hub", not menu.handle_back())
	await _frames()
	await _settings()
	await _quick()
	await _story()
	await _chase()
	await _garage()
	await _multiplayer()
	menu.queue_free()
	await _pause()
	await _results()
	await _old_app()

	Game.settings.merge(saved, true)
	Game.race_opts.clear()
	Game.race_opts.merge(saved_race)
	for k in keep:
		Game.set(k, keep[k])
	Game.save()
	MainMenu.return_to = ""
	print("ui_nav_test: %d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)

func _ok(name: String, cond: bool) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL " + name)

func _frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame

## The press Android sends: every node in the tree hears it.
func _android() -> void:
	await _frames(1)
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)

func _buttons(n: Node, text: String, out: Array) -> void:
	if n.is_queued_for_deletion():
		return
	if n is Button and (n as Button).text == text and (n as Button).is_visible_in_tree():
		out.append(n)
	for c in n.get_children():
		_buttons(c, text, out)

## Presses the topmost visible button with this text.
func _press(text: String) -> bool:
	var found := []
	_buttons(self, text, found)
	_ok("a '%s' button is there" % text, not found.is_empty())
	if found.is_empty():
		return false
	(found[-1] as Button).pressed.emit()
	await _frames()
	return true

## One step back, by either way.
func _back(android: bool, text := "GERİ") -> void:
	if android:
		await _android()
	else:
		await _press(text)

func _way(android: bool) -> String:
	return "android" if android else "button"

func _at_hub(what: String) -> void:
	_ok("%s: back at the hub" % what, menu.screen == null and menu.settings == null and menu._root.visible and menu.visible)

func _first_run() -> void:
	Game.first_run = true
	var m := MainMenu.new()
	add_child(m)
	await _frames()
	_ok("first run asks how to drive", m._choice != null)
	_ok("back on the first question is left to the app", not m.handle_back())
	m._choose("buttons")
	await _frames()
	_ok("choosing closes the question", m._choice == null and not Game.first_run)
	m.queue_free()
	await _frames()

func _open_menu() -> void:
	menu = MainMenu.new()
	add_child(menu)
	menu.start_race.connect(func(o: Dictionary) -> void: started.append(o.duplicate()))
	menu.multiplayer_pressed.connect(func() -> void:
		menu.visible = false
		mp = MultiplayerScreen.new()
		add_child(mp)
		mp.bind(FakeNet.new())
		mp.closed.connect(func() -> void:
			mp.queue_free()
			mp = null
			menu.visible = true))
	await _frames()

func _settings() -> void:
	for android in [false, true]:
		await _press("AYARLAR")
		_ok("settings open", menu.settings != null)
		menu.settings.show_tab(3)
		await _back(android, "TAMAM")
		_at_hub("settings " + _way(android))

func _quick() -> void:
	for free in [false, true]:
		var kind := "free" if free else "quick"
		for android in [false, true]:
			menu._tiles[kind].pressed.emit()
			await _frames()
			var s := menu.screen as RaceSetup
			_ok("%s opens" % kind, s != null and s.free == free and started.size() == (0 if not free else 1))
			s.open_picker()
			await _frames()
			await _back(android)
			_ok("%s picker closes first (%s)" % [kind, _way(android)], menu.screen == s and s.picker == null)
			s.open_picker()
			await _frames()
			var id := str(TrackDefs.all()[3].id)
			(s.picker.cards[id] as Button).pressed.emit()
			await _frames()
			_ok("%s picking a map returns" % kind, s.picker == null and s.opts.track == id)
			await _back(android)
			_at_hub("%s %s" % [kind, _way(android)])
		menu._tiles[kind].pressed.emit()
		await _frames()
		await _press("SÜRÜŞE BAŞLA" if free else "YARIŞA BAŞLA")
		var o: Dictionary = started[-1] if not started.is_empty() else {}
		_ok("%s start_race opts (%s)" % [kind, o], o.get("track", "") == ("istanbul" if free else TrackDefs.all()[3].id) and (o.get("mode") == "serbest") == free
			and not o.has("event") and not o.has("chase"))
		menu.close_screen()
		await _frames()

func _story() -> void:
	for android in [false, true]:
		Game.seen = {}
		menu._tiles.story.pressed.emit()
		await _frames()
		var s := menu.screen as StoryScreen
		_ok("story opens", s != null and s.selected != "")
		s.show_chapter(1)
		await _frames()
		var before := started.size()
		s.go.pressed.emit()
		await _frames()
		_ok("a locked chapter does not start", started.size() == before and s.dialogue == null)
		s.show_chapter(0)
		await _frames()
		s.go.pressed.emit()
		await _frames()
		_ok("BAŞLA talks first", s.dialogue != null and started.size() == before)
		await _back(android, "ATLA")
		if android:
			_ok("android back drops the talk, no race", s.dialogue == null and started.size() == before and menu.screen == s)
		else:
			_ok("ATLA goes to the race", started.size() == before + 1 and str(started[-1].get("event", "")) == s.selected)
		await _back(android)
		_at_hub("story " + _way(android))

func _chase() -> void:
	for android in [false, true]:
		for side in ["kacak", "polis"]:
			Game.seen = {}
			menu._tiles.chase.pressed.emit()
			await _frames()
			var s := menu.screen as ChaseScreen
			_ok("chase opens on the side choice", s != null and s.side == "")
			(s.side_buttons[side] as Button).pressed.emit()
			await _frames()
			_ok("%s list has its nights" % side, s.side == side and s.cards.size() == UiCareer.chase_series(side).size() and s.cards.size() > 0)
			var before := started.size()
			s.go.pressed.emit()
			await _frames()
			if s.dialogue:
				await _back(android, "ATLA")
				if android:
					_ok("android back drops the %s talk" % side, s.dialogue == null and started.size() == before)
					s.go.pressed.emit()
					await _frames()
					await _press("ATLA")
			else:
				_ok("%s without lines starts at once" % side, started.size() == before + 1)
			var o: Dictionary = started[-1]
			_ok("%s start_race opts (%s)" % [side, o], started.size() == before + 1 and str(o.get("chase", "")) == s.selected and o.get("mode") == side)
			await _back(android)
			_ok("%s list goes back to the choice (%s)" % [side, _way(android)], menu.screen == s and s.side == "")
			await _back(android)
			_at_hub("chase " + _way(android))
	# after a race the hub reopens where it was started
	MainMenu.return_to = "chase:polis"
	menu.queue_free()
	await _frames()
	await _open_menu()
	_ok("the hub reopens the police list", menu.screen is ChaseScreen and (menu.screen as ChaseScreen).side == "polis")
	menu.close_screen()
	await _frames()

func _garage() -> void:
	for android in [false, true]:
		var events := []
		var on := func(v: bool) -> void: events.append(v)
		menu.garage.connect(on)
		await _press("GARAJ")
		var s := menu.screen as GarageScreen
		_ok("garage opens", s != null and events == [true])
		for i in GarageScreen.TABS.size():
			s.show_tab(i)
			await _frames()
		s.show_tab(0)
		await _frames()
		var buy := ""
		for d in Game.CARS:
			if not Game.owned.has(d.id) and GarageScreen.lock_reason(d) == "" and int(d.price) <= Game.money:
				buy = d.id
				break
		if buy != "":
			var money := Game.money
			s.browse(buy)
			_ok("browsing changes the showroom", not menu.preview_look().is_empty())
			s.press_action()
			_ok("first tap only asks", s.confirm == buy and Game.money == money)
			await _back(android)
			_ok("back cancels the purchase (%s)" % _way(android), menu.screen == s and s.confirm == "" and not Game.owned.has(buy))
		await _back(android)
		_at_hub("garage " + _way(android))
		_ok("garage camera released", events == [true, false])
		menu.garage.disconnect(on)

func _multiplayer() -> void:
	for android in [false, true]:
		menu._tiles.multi.pressed.emit()
		await _frames()
		_ok("multiplayer opens", mp != null and mp.page == "choose")
		mp.show_page("code")
		await _frames()
		await _back(android)
		_ok("code page goes back to the first page (%s)" % _way(android), mp != null and mp.page == "choose")
		mp.net.create(false)
		mp.net.opened(false, 0, 0)
		await _frames()
		mp.open_options()
		await _frames()
		await _back(android, "TAMAM")
		_ok("lobby options close first (%s)" % _way(android), mp.page == "lobby" and not mp._options.visible)
		await _back(android, "AYRIL")
		_ok("leaving a room asks first (%s)" % _way(android), ConfirmBox.current != null and mp.page == "lobby")
		await _back(android, "HAYIR")
		await get_tree().create_timer(0.2).timeout
		_ok("no keeps the room (%s)" % _way(android), ConfirmBox.current == null and mp.page == "lobby")
		await _back(android, "AYRIL")
		await _press("EVET")
		_ok("leaving the lobby (%s)" % _way(android), mp.page == "choose")
		await get_tree().create_timer(0.2).timeout
		await _back(android)
		_ok("multiplayer closed", mp == null)
		_at_hub("multiplayer " + _way(android))

func _pause() -> void:
	for android in [false, true]:
		var p := PauseMenu.new()
		add_child(p)
		var resumed := [0]
		p.resume.connect(func() -> void: resumed[0] += 1)
		await get_tree().create_timer(0.3).timeout
		await _press("AYARLAR")
		_ok("pause settings open", p._settings != null)
		await _back(android, "TAMAM")
		_ok("back leaves the settings only (%s)" % _way(android), p._settings == null and resumed[0] == 0)
		var left := [0]
		p.quit.connect(func() -> void: left[0] += 1)
		await _press("ANA MENÜ")
		_ok("leaving a race asks first", ConfirmBox.current != null and left[0] == 0)
		await _back(android, "HAYIR")
		await get_tree().create_timer(0.2).timeout
		_ok("no stays in the pause menu (%s)" % _way(android), ConfirmBox.current == null and left[0] == 0 and resumed[0] == 0)
		await _press("ANA MENÜ")
		await _press("EVET")
		_ok("yes leaves once", left[0] == 1)
		await get_tree().create_timer(0.2).timeout
		await _back(android, "DEVAM ET")
		_ok("back resumes (%s)" % _way(android), resumed[0] == 1)
		p.queue_free()
		await _frames()

func _results() -> void:
	var rows := [{"pos": 1, "name": "Oyuncu", "color": Color.BLUE, "is_player": true, "time": 100.0, "best_lap": 50.0},
		{"pos": 2, "name": "Kaan", "color": Color.RED, "is_player": false, "time": 101.0, "best_lap": 50.5}]
	var first := str(UiCareer.chapters()[0].events[0].id)
	for android in [false, true]:
		Game.story = {first: 3}
		if UiCareer.node() and "stars" in UiCareer.node():
			UiCareer.node().stars = {first: 3}
		var r := ResultsScreen.new()
		add_child(r)
		var got := {"menu": 0, "next": []}
		r.menu.connect(func() -> void: got.menu += 1)
		r.next_event.connect(func(o: Dictionary) -> void: got.next.append(o))
		# the second pass hands the id over the way Race does, inside `opts`
		var info := {"mode": "klasik", "stars": 3, "won": true, "money": 3000, "xp": 100, "unlocked": [], "next": ""}
		if android:
			info["opts"] = {"event": first}
		else:
			info["event"] = first
		r.show_results(rows, info)
		await _frames()
		if r.dialogue:
			await _back(android, "ATLA")
			_ok("back ends the closing talk (%s)" % _way(android), r.dialogue == null and got.menu == 0)
		_ok("SONRAKİ is offered", r.next_button != null)
		if r.next_button:
			r.next_button.pressed.emit()
			await _frames()
			if r.dialogue:
				await _back(android, "ATLA")
			if android:
				_ok("android back before the next race does not start it", got.next.is_empty() and got.menu == 0)
			else:
				_ok("SONRAKİ sends the next race", got.next.size() == 1 and str(got.next[0].get("event", "")) == UiCareer.next_id(first))
		await _back(android, "BÖLÜME DÖN")
		_ok("results go back (%s)" % _way(android), got.menu == 1)
		r.queue_free()
		await _frames()

## An app that still listens to play_pressed gets the options through Game.race_opts.
func _old_app() -> void:
	var m := MainMenu.new()
	add_child(m)
	var played := [0]
	m.play_pressed.connect(func() -> void: played[0] += 1)
	await _frames()
	Game.race_opts["event"] = "stale"
	m.open_quick(false)
	await _frames()
	await _press("YARIŞA BAŞLA")
	_ok("play_pressed still works without start_race", played[0] == 1)
	_ok("no story id sticks to a quick race", not Game.race_opts.has("event"))
	m.queue_free()
	await _frames()
