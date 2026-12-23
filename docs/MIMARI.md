# Ultimate Street Racing – architecture contract (stage 1)

Godot 4.5.1, typed GDScript, tabs, Mobile renderer (must also survive the gl_compatibility fallback).
Target: mid-range Android phone, landscape, 60 fps at medium. UI text in Turkish (correct ı/İ/ş/ğ).
Original identity only: no real car brands, logos, or copied game designs.

Units metres/seconds. Forward is -Z. The car origin is on the ground at the centre of the wheelbase.

Read first: scripts/core/{game,track_data,track_defs}.gd, scripts/car/{car_sim,car_input}.gd.
Those files plus scripts/race/* and scenes/main.tscn belong to the ARCHITECT. Do not edit them; report needs instead.

## Modules and public APIs

### CAR (scripts/car/car_visual.gd, assets/cars/*, tools/make_car.py)
`class_name CarVisual extends Node3D`
- `func setup(paint: Color, is_player: bool) -> void`
- `func set_paint(c: Color) -> void`
- `func sync(sim: CarSim, inp: CarInput, dt: float) -> void`  – called each frame; the CALLER sets this node's
  global_transform. sync does wheel spin/steer, body roll/pitch lean, brake lights, nitro flames, tyre smoke,
  skid marks (sim.drifting or hard braking), sparks when sim.ev_hit > 1.5.
- `func set_headlights(on: bool)`; `func set_showroom(on: bool)` (garage: no smoke, no skids)
Budget: LOD0 <= 45k triangles, LOD1 (rivals) <= 12k. Paint is a separate material.

### WORLD (scripts/track/track_world.gd, scripts/core/quality.gd, shaders/*, assets/tex, assets/sky)
`class_name TrackWorld extends Node3D`
- `func build(t: TrackData) -> void` – road, barriers, scenery, sky, lights, WorldEnvironment, start gantry at s=0
- `func set_start_lights(n: int)` – 0 off, 1..3 red lights lit, 4 = green
Autoload `Quality` (extends Node): `level` 0 low / 1 medium / 2 high; `signal changed`; `func apply(level: int)`;
  helper `func pick(lo, md, hi)`. Reads Game.settings.quality at start and listens to Game.settings_changed.
  Owns viewport 3D scale, MSAA, shadows, glow, particle density.

### UI (scripts/ui/*)
- `class_name TouchControls extends Control`: `func read(inp: CarInput) -> void` fills steer/throttle/brake/nitro
  from tilt, on-screen wheel or arrow buttons (Game.settings.control) AND keyboard (arrows/WASD, space = brake/drift, shift = nitro).
  `func set_active(on: bool)`. If settings.auto_gas, throttle = 1 unless braking.
- `class_name RaceHud extends CanvasLayer`: `func bind(race: Node)`; reads race fields each frame:
  `race.player: CarSim`, `race.position: int`, `race.total: int`, `race.lap: int` (1-based), `race.laps: int`,
  `race.time: float`, `race.lap_time: float`, `race.standings: Array` of {name, color, is_player, gap, progress},
  `race.track: TrackData`, `race.cars: Array[CarSim]`, `race.state: String` ("intro","countdown","racing","finished").
  `func countdown(n: int)` 3,2,1,0=BAŞLA; `func toast(text: String)`; `signal pause_pressed`; property `controls: TouchControls`.
- `class_name MainMenu extends CanvasLayer`: signals `play_pressed`, `paint_changed`; transparent centre-right,
  the 3D car showroom is rendered behind it.
- `class_name PauseMenu extends CanvasLayer`: signals `resume`, `restart`, `quit`; process_mode ALWAYS.
- `class_name ResultsScreen extends CanvasLayer`: `func show_results(rows: Array, info: Dictionary)`;
  rows {pos, name, color, is_player, time (sec, <0 = unfinished), best_lap}; info {track, new_record}; signals `again`, `menu`.
- `class_name SettingsPanel extends Control`: signal `closed`; reused by menu and pause.
All built from code with a shared theme in scripts/ui/ui_theme.gd.

### AUDIO (scripts/audio/*, assets/audio/*, tools/make_audio.py)
Autoload `Sfx`: `play(name: String, volume := 1.0, pitch := 1.0)`, `music(name: String)` ("menu","race",""), honours settings.music/sfx live.
  names: click, count, go, shift, nitro_start, hit_small, hit_big, land, win, lose, lap
`class_name CarAudio extends Node3D`: `func setup(is_player: bool)`, `func sync(sim: CarSim, dt: float)` – engine by rpm, wind, skid loop, nitro loop, shift/hit/land events.

## Local testing
`godot` is 4.5.1. Render without a GPU (slow, llvmpipe):
`xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --rendering-method mobile -s tests/yourtest.gd`
Save images with `root.get_texture().get_image().save_png("shots/x.png")` and LOOK at them with the Read tool; iterate until good.
Autoloads are not resolvable at compile time in `-s` scripts: prefer a small test scene (`godot --path . res://tests/x.tscn`).
Run `godot --headless --path . --import` after adding assets. Only 2 CPU cores are shared by everyone: keep renders few and small.
Work only in your own files. Never run git commands. Test scenes go in tests/ prefixed with your module name.
