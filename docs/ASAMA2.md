# Stage 2 contract (adds to MIMARI.md)

The rules of MIMARI.md still hold (own files only, no git, look at your renders, 2 slow CPU cores).
ARCHITECT owns scripts/core/{game,track_data,track_defs}.gd, scripts/car/{car_sim,car_input}.gd, scripts/race/*, scripts/net/*, project.godot.
Genre conventions (nitro timing, ramps, knockdowns, assisted driving) are fine; names, visuals, icons and wording must be our own.

## New simulation state (CarSim, read it)
nitro_level 0..3, nitro_t, nitro_full, nitro_locked, windows NITRO_PERFECT / NITRO_STORM; spin_t, wreck_t, ghost_t, roll_dir, out;
trick_angles() -> Vector2(roll about the nose, yaw), applied by the RACE to CarVisual via `set_trick(angles)`.
Events for one tick: ev_nitro_start, ev_nitro_up (2 perfect, 3 storm, -1 missed), ev_bottle, ev_trick (1 barrel roll, 2 flat spin), ev_wreck, ev_knock.
Track: track.ramps [{s, lat, width, len, h, roll}] surface = road + h*u^1.6; track.bottles [{s, lat}].
Game.settings / Game.DEFAULTS / Game.race_opts / Game.set_race_opt / Game.reset_settings: see game.gd.

## WORLD
- Ramp meshes that match track.ramp_height exactly (road-works / show-ramp look, chevrons, lights, visible from 150 m; roll ramps with a twisted side fin in another colour), added in build().
- `func update_bottles(race_time: float, player_progress: float)`: floating, turning nitro canisters (own design, glowing) at track.bottles, 1 m high; the player's collected one is hidden via `func hide_bottle(i: int, seconds: float)`.
- `func set_conditions(weather: String, tod: String)` weather acik|yagmur, tod aksam|gece, callable between races, < 0.5 s. Rain: rain streaks that follow the camera, splashes, wetter road, greyer sky, haze. gece: deep blue night, moon, brighter city lights. All four combinations must keep the road readable.

## CAR + AUDIO
- CarVisual: `set_trick(a: Vector2)` rotates the body+wheels pivot (roll around the car's centre at 0.55 m, yaw around the vertical); flames by nitro_level (1 amber-blue, 2 cyan, 3 violet-white with a shock ring on ev_nitro_up == 3); wreck: smoke, sparks, flicker; ghost_t: blinking transparency (cheap); `set_ghost`. hide when sim.out (fade).
- Sfx names added: nitro_perfect, nitro_storm, nitro_miss, bottle, trick, wreck, knock, eliminated, join, chat; loops: rain (Sfx.ambience("rain"|"")).
- Settings key "engine" is a separate volume for engine sounds (bus Engine).

## UI
MainMenu: signals `play_pressed` (opens race setup itself, emitted when YARIŞA BAŞLA is pressed there), `multiplayer_pressed`, `paint_changed`.
- RaceSetup panel: mode (Klasik / Eleme / Zamana Karşı), laps 1-5 (hidden for Eleme), rivals 1-3 (hidden for Zamana Karşı), difficulty, weather, time of day, knockdown on/off, one-line explanation of the mode, best time via Game.best.get(Game.record_key(...), -1).
- SettingsPanel with tabs: Kontrol, Yardım, Görüntü, Ses, Oyuncu. Every key in Game.DEFAULTS except those not meaningful for the chosen control (dim them). "Varsayılana dön".
- TouchControls: scheme "easy" (Kolay Sürüş): the car steers and accelerates itself; the player picks a lane by tapping / swiping left or right half -> property `lane: int` (-1,0,1, public, reset by set_active), and has big DRIFT and NİTRO buttons. Honour lefty (mirror), btn_scale, hud_alpha, steer_sens. A camera button in RaceHud cycles Game.settings.camera 0 Yakın 1 Uzak 2 Kaput. NİTRO is a TAP now: draw the timing ring on the button from sim.nitro_t with the perfect window highlighted and the storm window when nitro_full; readable feedback for ev_nitro_up.
- RaceHud additional fields: `race.is_net: bool`, `race.net_status: String` ("" ok, otherwise a banner such as "Bağlantı koptu, yeniden bağlanılıyor…"), `race.ping: int` ms (-1 none), `race.mode`, `race.elim_left: float` (seconds to the next elimination, -1 none), standings rows get `out: bool`. unit km/h or mph. Names above rival cars: `race.tags: Array` of {pos: Vector3, name, color, dist} drawn with cam.unproject_position if Game.settings.names.
- `class_name MultiplayerScreen extends CanvasLayer` (scripts/ui/multiplayer_screen.gd): `func bind(net: NetClient)`; signal `closed`. Pages: (1) choose: player name, ODA KUR / ODAYA KATIL; if net.has_internet() a switch İnternet | Aynı Wi-Fi, otherwise only the Wi-Fi mode with the text "Telefonlar aynı Wi-Fi'da ya da birinin internet paylaşımında (hotspot) olmalı."; (2) code entry with an own big key grid (alphabet NetClient.ALPHABET, 5 chars internet, 7 chars Wi-Fi) and paste; (3) lobby: huge room code, KOPYALA / PAYLAŞ (copies an invitation text), 4 slots with name, paint colour, ready tick, ping, host crown, "Bağlantı koptu", bot fill; host can change race options (same controls as RaceSetup, broadcast live, read-only for the others) and start; the others have HAZIRIM; quick messages (Selam! / Hazır mısın? / İyi yarıştı / Bir daha!).
- PauseMenu.setup(is_net: bool): online the race goes on: title "MENÜ", no restart.
- ResultsScreen.show_results(rows, info): info.is_net -> `again` button reads "LOBİYE DÖN"; info.mode; rows may have out: true -> "ELENDİ"; left: true -> "AYRILDI".

### NetClient API (scripts/net/net_client.gd, architect; a fake with the same API is enough for your tests)
signals: `state_changed(state: String)` ("idle","connecting","lobby","racing","reconnecting"), `room_changed()`, `failed(message: String)` Turkish text, `chat(slot: int, text_id: int)`
props: `state`, `room: Dictionary` {code, lan, host: slot, you: slot, players: [{slot, name, paint, ready, ping, connected, bot}], opts: Dictionary like Game.race_opts plus "fill": bool}
funcs: `has_internet() -> bool`, `create(lan: bool)`, `join(code: String)`, `leave()`, `set_ready(on: bool)`, `set_opts(d: Dictionary)`, `start()`, `send_chat(id: int)`, `can_resume() -> bool`, `resume()`, const ALPHABET.
