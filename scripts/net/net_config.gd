class_name NetConfig
## Everything about where and how to connect.
const PROTOCOL := 3
## Public game server, for example "wss://usr-server.fly.dev". Empty = internet rooms are hidden in the app.
const SERVER_URL := ""
## Free Firebase project that connects phones over the internet; the host's phone runs the race.
## Both values are public client settings, not secrets; access is limited by firebase/database.rules.json.
const FIREBASE_DB := "https://ultimate-street-racing-7e205-default-rtdb.europe-west1.firebasedatabase.app"
const FIREBASE_KEY := "AIzaSyAOok83GdZP_5kMxRHQ8B1LESaEucI7C3U"
const LAN_PORT := 47777
const RELAY_PORT := 47778
const ALPHABET := "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"  # 32 symbols without 0/O/1/I
const GO_TICK := 240        # race starts 4 s after tick 0
const SNAP_EVERY := 3       # 20 snapshots per second
const RELAY_SNAP_EVERY := 4  # 15 per second through Firebase
const RESUME_SECONDS := 60.0

static func url() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--net-url="):
			return a.substr(10)
	return SERVER_URL

static func firebase_db() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--net-fb="):
			return a.substr(9)
	return FIREBASE_DB

static func new_code() -> String:
	var s := ""
	for x in Crypto.new().generate_random_bytes(5):
		s += ALPHABET[x & 31]
	return s

static func clean_name(v: Variant) -> String:
	var o := ""
	for ch in str(v).strip_edges().left(14):
		if ch.unicode_at(0) >= 32 and ch != "[" and ch != "]":
			o += ch
	return o if o != "" else "Oyuncu"

## Wi-Fi rooms: the code is the host's IPv4 address plus a 3-bit checksum, 7 symbols.
static func ip_to_code(ip: String) -> String:
	var p := ip.split(".")
	if p.size() != 4:
		return ""
	var n := 0
	var chk := 5
	for x in p:
		n = (n << 8) | int(x)
		chk = (chk * 31 + int(x)) & 0xffff
	n = (n << 3) | (chk % 7)
	var out := ""
	for i in 7:
		out = ALPHABET[n & 31] + out
		n >>= 5
	return out

static func code_to_ip(code: String) -> String:
	if code.length() != 7:
		return ""
	var n := 0
	for ch in code:
		var k := ALPHABET.find(ch)
		if k < 0:
			return ""
		n = (n << 5) | k
	var ip := n >> 3
	var s := "%d.%d.%d.%d" % [(ip >> 24) & 255, (ip >> 16) & 255, (ip >> 8) & 255, ip & 255]
	return s if ip_to_code(s) == code else ""

static func local_ip() -> String:
	var best := ""
	var score := 0
	for f in IP.get_local_interfaces():
		var nm: String = str(f.name).to_lower()
		for a: String in f.addresses:
			if a.count(".") != 3 or a.begins_with("127.") or a.begins_with("169.254."):
				continue
			var sc := 0
			if a.begins_with("192.168."):
				sc = 30
			elif a.begins_with("10."):
				sc = 10
			elif a.begins_with("172."):
				var b := int(a.split(".")[1])
				sc = 20 if b >= 16 and b <= 31 else 0
			if sc == 0:
				continue
			if nm.contains("wlan") or nm.contains("ap") or nm.contains("en0") or nm.contains("bridge"):
				sc += 40
			if nm.contains("rmnet") or nm.contains("ccmni") or nm.contains("tun") or nm.contains("pdp"):
				sc -= 60
			if sc > score:
				score = sc
				best = a
	return best

static func clean_opts(d: Dictionary) -> Dictionary:
	var o := {}
	var def := TrackDefs.get_def(str(d.get("track", "bogaz")))
	o["track"] = def.id
	o["mode"] = d.get("mode") if d.get("mode") in ["eleme", "sehir"] else "klasik"
	o["laps"] = clampi(int(d.get("laps", 2)), 1, 5)
	o["rivals"] = 3
	o["level"] = clampi(int(d.get("level", 1)), 0, 2)
	o["weather"] = d.get("weather") if d.get("weather") in ["acik", "yagmur", "kar", "sis", "firtina"] else "acik"
	o["tod"] = d.get("tod") if d.get("tod") in ["gunduz", "aksam", "gece"] else "aksam"
	o["knock"] = bool(d.get("knock", true))
	o["fill"] = bool(d.get("fill", true))
	o["traffic"] = bool(d.get("traffic", false))
	o["skills"] = bool(d.get("skills", true))
	return o

## What the others see of a player's car. Online races use equal physics for everybody.
static func clean_look(v: Variant) -> Dictionary:
	var d: Dictionary = v if v is Dictionary else {}
	var body := "falkon"
	for c in Game.CARS:
		if c.body == d.get("body"):
			body = c.body
	return {"body": body, "rim": clampi(int(d.get("rim", 0)), 0, 4), "stripe": clampi(int(d.get("stripe", 0)), 0, 5), "wing": clampi(int(d.get("wing", 0)), 0, 2)}
