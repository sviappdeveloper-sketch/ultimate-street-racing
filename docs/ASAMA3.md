# Stage 3 contract (adds to MIMARI.md and ASAMA2.md; same working rules)

Rules again: only your own files, no git, look at your renders, 2 slow CPU cores shared by several people (few, small renders), typed GDScript, everything visible in correct plain Turkish.
Original identity: no real car makes, brands, police logos, game names or copied designs.
People: drivers are MEN wearing closed racing suits and full-face helmets (visor down). No women, no girls, no pin-up or billboard figures. Police officers likewise men in uniform or helmet. No alcohol, gambling, tobacco or religious jokes in texts or signs.
Data owned by the ARCHITECT (read them): scripts/core/game.gd (CARS, UPGRADES, ABILITIES, money, owned, story, chase), track_defs.gd, track_layouts.gd (22 tracks: id, title, place, theme, weather, tod, zones).

## Modes (Game.race_opts.mode)
klasik, eleme, zaman, drift (score), hiz (speed cameras: sum of speeds), serbest (free ride, no end, traffic, any track), kacak (you flee from the police), polis (you are the police and must stop the fugitives).

## WORLD (W1 framework + W2/W3 prop libraries)
TrackWorld.build(t) must build ANY of the 22 tracks from t.theme and t.zones. Zone names: city bridge hill tunnel coast (existing look of Boğaz stays unchanged) plus
open forest meadow village farm mountain canyon desert ruins snow jungle lava harbor industrial airport circuit downtown neon.
scripts/track/themes.gd: `class_name Themes`, `static func get_theme(id: String) -> Dictionary` with sky, light, fog, ground colours, terrain style and amplitude, sea level or none, building and tree sets, barrier and lamp style, road tint, skyline. Themes: bogaz istanbul_gunduz kapadokya toros karadeniz ege dubai_col dubai_marina tokyo japon_dag alp kutup kanyon sahra tropik volkan liman havaalani ring ring_gece metropol ova.
set_conditions(weather, tod): weather acik yagmur kar sis firtina(sand storm); tod gunduz aksam gece; all must work on every theme (the default pair of each track must look best). kutup at night has an aurora.
Building one track: <= 3 s on a desktop core; old tracks freed completely; medium <= 120 draws and 250k triangles; nothing intrudes on the road (tests/world_check for all 22 tracks).
`func set_roadblocks(list: Array)` list of {s, lat} : police barrier props at those places. `func set_strips(list: Array)` spike strips {s, lat}. `func set_speed_cams(list: Array)` list of s: camera gantry with a flash `func flash_cam(i)`.
W2 file scripts/track/props_nature.gd (`class_name PropsNature`), W3 file scripts/track/props_urban.gd (`class_name PropsUrban`), both only:
`const NAMES := {name: {"r": footprint radius m, "h": height m, "far": bool}}` and `static func make(name: String, variant: int, far: bool) -> Geo` (Geo = scripts/track/geo.gd; vertex colours, `e` = emission/roughness channel as in the existing code), origin on the ground, +Z = towards the road, 2-3 variants, near <= 900 tris for repeats, <= 6000 for landmarks, far version <= 80.
W2 names: fairy_chimney fairy_cluster rock_red rock_grey boulder arch_rock mesa_wall dune cactus dead_tree snow_pine snow_bank ice_block iceberg hut_snow lava_rock basalt_column volcano maple_red maple_orange bamboo torii_like_gate(plain wooden gate, no religious signs) stone_lantern jungle_tree fern_clump banana_plant bamboo_hut sunflower_field hay_bale windmill_old farm_fence tractor barn beehive tea_terrace wooden_house_yayla stone_bridge_small ruin_column ruin_wall ruin_theatre olive_tree cypress_far balloon(hot air balloon, floats) waterfall cliff_grey flock_sheep.
W3 names: skyscraper_a..skyscraper_h(own shapes, lit windows) sky_twin sky_sail sky_needle neon_block_a..neon_block_e neon_sign_v vending_box overhead_wires container_stack container_single gantry_crane harbor_crane ship_cargo warehouse silo tank_farm chimney_stack pipes hangar control_tower airliner jet_small runway_light radar grandstand pit_building tyre_wall catch_fence marshal_post podium flood_light gas_station roadworks billboard_a..billboard_c yacht pier lighthouse mosque_small_day(generic) apartment_day_a..apartment_day_d market_stall ferris_wheel stadium water_tower telecom_mast wind_turbine toll_gate parked_car_a..parked_car_c bus_stop police_barrier spike_strip speed_camera.

## CARS (scripts/car/*visual*, assets/cars/*, tools/make_car.py)
- One GLB per Game.CARS[].body (10 clearly different silhouettes) plus `devriye` (police saloon: dark blue and white own livery, text "POLİS", roof light bar) and traffic `trafik_hatch trafik_sedan trafik_van trafik_taxi(yellow, "TAKSİ") trafik_kamyon trafik_otobus`. LOD0 <= 45k, LOD1 <= 12k, traffic <= 3k triangles. Existing material names; new ones allowed.
- A driver with helmet, visor and gloves on the wheel is visible in every car (simple torso, arms move with steering in LOD0).
- `CarVisual.setup_car(look: Dictionary, is_player: bool)` look = {body, paint: Color, rim: 0..4, stripe: 0..5 (own stripe patterns in the paint shader, second colour), wing: 0..2, helmet: Color, police: bool}. The old `setup(paint, is_player)` = falkon. `set_look(look)` changes it live in the garage.
- Damage: sim.hp (1..0) adds dirt, dents by shader, smoke below 0.4. Police: `set_siren(on: bool)` flashing blue/red bar with cheap light on the road.
- sim.shield_t > 0 energy bubble, sim.emp_t > 0 sparks and flicker, sim.ev_ability "sok": ring wave. Headlights/brake lights as before.
- `class_name TrafficVisual extends Node3D`: `setup(type: int, paint: Color)`, caller moves it; wheels spin by `roll(dist: float)`; indicator and brake lights optional.
- `class_name HelmetPortrait extends Control` (scripts/car/helmet_portrait.gd): drawn or 3D-rendered bust of a helmeted driver for dialogues, `setup(helmet: Color, suit: Color, accent: Color, style: int)`, six helmet designs, small idle movement, `talk(on: bool)`.

## AUDIO
Real recordings (all CC0) are in /home/claude/tools/rec (SOURCES.md / CREDITS.md there). CarAudio.setup(is_player, engine: String = "v10", police := false).
Sound sets: v10 v8f v8m i6t i4 f4 f1v6 f1v8. Extra sounds: siren_a siren_b (synth is fine), horn, emp, shield, spike, cash, unlock, star, police radio beeps, heli_far, thunder, wind_storm; ambience names rain wind storm city sea; music: menu, race, race2, chase, story, free (different moods).

## CORE additions the others read (architect)
CarSim: hp 0..1, emp_t, shield_t, tire_t, ability: String, ab_cd (seconds left), ab_max, drift_score, combo, ev_ability: String, ev_near (near miss), ev_traffic, is_cop.
RaceCore: traffic (positions are a pure function of time), strips, roadblocks, cams, heat 1..5, bust 0..1, escape 0..1, score.
Career (scripts/core/career.gd, autoload `Career`): `chapters() -> Array`, `event(id) -> Dictionary`, `chase_series(side) -> Array`, `is_open(id) -> bool`, `start options`, `finish(id, result) -> Dictionary {stars, money, xp, unlocked: [..]}`.

## STORY DATA (scripts/core/story_data.gd, writer)
`class_name StoryData`; `const CHAPTERS := [ {id, title, place, intro: [lines], boss: {name, nick, helmet, suit, accent (Color), style 0-5, car, text}, events: [ {id, title, track, mode, laps, rivals, target, weather, tod, traffic, brief, before: [lines], after_win: [lines], after_lose: [lines], money, xp} ] } ]` line = {who: String, text: String}. 5 chapters with 7 events each (the 7th = duel with the boss, mode klasik, rivals 1), all 22 tracks used. `const CAST := {who: {name, helmet, suit, accent, style}}`.
`const CHASE := {"kacak": [12 episodes], "polis": [12 episodes]}` a connected two-sided series: the same nights seen from the fugitive's and from the policeman's side; episode = {id, title, track, weather, tod, heat 1-5, seconds or targets, brief, before, after_win, after_lose, money, xp}.

## UI
Main menu becomes a hub: EFSANE MODU (story), KOVALAMACA (choose KAÇAK or POLİS, then 12 episodes), HIZLI YARIŞ (map choice with 22 maps, mode, options), SERBEST SÜRÜŞ, ÇOK OYUNCULU, GARAJ, AYARLAR; money, level, car name.
- MapPicker (reusable; also for the multiplayer host): cards with name, place, small drawn outline of the track from its points, length, theme colours, best time.
- StoryScreen: chapter list as a road map, event nodes with stars, locked/open, boss card, prize; DialogueBox (HelmetPortrait left/right, typewriter text, tap to go on, ATLA).
- ChaseScreen: big two-sided choice, episode list with stars.
- Garage: 3D car behind; tabs ARAÇLAR (buy, choose, lock reason), GELİŞTİR (4 upgrades, price, before/after bars), GÖRÜNÜM (paint, rims, stripes, wing), YETENEK (4 skills).
- HUD: skill button with cooldown ring; police HUD (heat stars, YAKALANMA bar, KAÇIŞ bar, or for the police: targets with health and time left); drift score and combo; speed-camera results; free-ride panel; near-miss and combo popups; targets/objective line at the start.
- Results: money and XP counting up, stars, unlocks, NEXT EVENT.
Signals of MainMenu: `start_race(opts: Dictionary)` (opts like Game.race_opts plus optional `event: String` or `chase: String`), `multiplayer_pressed`, `look_changed`, `garage(on: bool)`.
