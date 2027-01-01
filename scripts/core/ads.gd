extends Node
## One full-screen ad between races (Android and iOS). Without the plugin, without internet or
## before the ad has arrived the game simply goes on.

const TEST_UNIT := "ca-app-pub-3940256099942544/1033173712"   # Google's public test ad
const STORE_UNIT := "ca-app-pub-5425620592844224/8795312670"   # USR "Yaris sonu gecis" (AdMob)
const IOS_TEST_UNIT := "ca-app-pub-3940256099942544/4411468910"   # Google's public iOS test ad
const IOS_STORE_UNIT := "ca-app-pub-5425620592844224/7137375400"   # USR "Yaris sonu gecis iOS"
const GAP_MS := 5 * 60 * 1000   # at most one ad every 5 minutes
const GIVE_UP := 4.0   # seconds of running game without an answer: never trap the player

var plugin: Object
var showing := false
var _then := Callable()
var _t := 0.0
var _last_ms := 0   # game start counts as the last ad: the first one comes 5 minutes in

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if plugin == null and Engine.has_singleton("UsrAds"):
		use(Engine.get_singleton("UsrAds"))

func use(p: Object) -> void:
	plugin = p
	plugin.connect("closed", _done)
	plugin.call("start", unit_id())

func unit_id() -> String:
	var store := OS.has_feature("magaza")
	if OS.get_name() == "iOS":
		return IOS_STORE_UNIT if store else IOS_TEST_UNIT
	return STORE_UNIT if store else TEST_UNIT

## Shows the ad if one is waiting, then runs `then`. Always runs it exactly once.
func between(then: Callable) -> void:
	if showing:
		return
	if Time.get_ticks_msec() - _last_ms < GAP_MS:
		then.call()
		return
	if plugin == null or not plugin.call("isReady"):
		if plugin != null:
			plugin.call("load")
		then.call()
		return
	showing = true
	_last_ms = Time.get_ticks_msec()
	_then = then
	_t = 0.0
	AudioServer.set_bus_mute(0, true)
	plugin.call("show")

func _process(dt: float) -> void:
	if showing:
		_t += minf(dt, 0.1)   # the frame after the ad closes is one long step
		if _t > GIVE_UP:
			_done()

func _done() -> void:
	if not showing:
		return
	showing = false
	AudioServer.set_bus_mute(0, false)
	var c := _then
	_then = Callable()
	if c.is_valid():
		c.call()
