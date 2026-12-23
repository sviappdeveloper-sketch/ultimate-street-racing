class_name Themes
extends RefCounted
## Data for every track theme: sky and light per time of day, terrain, road, sea, and what each
## zone is dressed with. Colours of sky / light are linear, ground colours are sRGB vertex colours.
##
## Scatter layer: [items, every_m, d_min, d_max, chance, opts]
##   items: "n:name" PropsNature, "u:name" PropsUrban, "t:type" foliage tree, "b:kind" building
##   opts: scale [lo, hi], side (+1 sea/outer side only, -1 inner only), face ("road"|"any"|"along"), sink

const ALL_IDS := ["bogaz", "istanbul_gunduz", "kapadokya", "toros", "karadeniz", "ege", "dubai_col", "dubai_marina",
	"tokyo", "japon_dag", "alp", "kutup", "kanyon", "sahra", "tropik", "volkan", "liman", "havaalani", "ring",
	"ring_gece", "metropol", "ova"]

# ---------------------------------------------------------------- sky / light presets

const DAY := {
	"hor_a": Vector3(0.50, 0.66, 0.82), "hor_b": Vector3(0.95, 0.90, 0.78), "low_a": Vector3(0.30, 0.52, 0.82), "low_b": Vector3(0.55, 0.68, 0.85),
	"mid_col": Vector3(0.13, 0.33, 0.72), "top_col": Vector3(0.035, 0.13, 0.46), "lit_a": Vector3(0.85, 0.87, 0.92), "lit_b": Vector3(1.15, 1.08, 0.95),
	"cloud_dark": Vector3(0.45, 0.52, 0.68), "sun_glow": Vector3(0.5, 0.42, 0.25), "sun_core": Vector3(6.0, 5.2, 3.8), "ground_col": Vector3(0.20, 0.22, 0.24),
	"sun": Color(1.0, 0.93, 0.80), "sun_e": 1.45, "amb": Color(0.52, 0.64, 0.92), "amb_e": 0.78,
	"fill": Color(0.65, 0.75, 1.0), "fill_e": 0.22, "fog": Color(0.47, 0.60, 0.76), "fog_d": 0.00048, "scatter": 0.08,
	"sat": 1.14, "con": 1.07, "exp": 0.93, "key": Vector3(-0.55, 0.62, 0.55), "sun_dir": Vector3(-0.60, 0.55, 0.58)}

const EVE := {
	"hor_a": Vector3(0.62, 0.30, 0.30), "hor_b": Vector3(1.60, 0.62, 0.12), "low_a": Vector3(0.28, 0.22, 0.46), "low_b": Vector3(0.82, 0.34, 0.24),
	"mid_col": Vector3(0.09, 0.15, 0.40), "top_col": Vector3(0.015, 0.035, 0.14), "lit_a": Vector3(0.65, 0.25, 0.28), "lit_b": Vector3(1.8, 0.75, 0.22),
	"cloud_dark": Vector3(0.10, 0.07, 0.17), "sun_glow": Vector3(1.6, 0.7, 0.2), "sun_core": Vector3(3.0, 1.6, 0.6), "ground_col": Vector3(0.08, 0.06, 0.08),
	"sun": Color(1.0, 0.66, 0.38), "sun_e": 1.55, "amb": Color(0.56, 0.52, 0.76), "amb_e": 0.95,
	"fill": Color(0.45, 0.55, 1.0), "fill_e": 0.32, "fog": Color(0.50, 0.28, 0.33), "fog_d": 0.00070, "scatter": 0.25,
	"sat": 1.12, "con": 1.05, "exp": 1.0, "key": Vector3(-0.72, 0.36, 0.50), "sun_dir": Vector3(-0.93, 0.09, -0.36)}

const NIGHT := {
	"night_lo": Vector3(0.050, 0.085, 0.210), "night_mid": Vector3(0.012, 0.028, 0.105), "night_top": Vector3(0.002, 0.005, 0.028),
	"town_glow": Vector3(0.020, 0.012, 0.016), "ground_col": Vector3(0.012, 0.018, 0.045),
	"sun": Color(0.50, 0.64, 1.0), "sun_e": 0.72, "amb": Color(0.29, 0.37, 0.70), "amb_e": 1.0,
	"fill": Color(0.75, 0.48, 0.85), "fill_e": 0.18, "fog": Color(0.035, 0.055, 0.135), "fog_d": 0.00080, "scatter": 0.0,
	"sat": 1.12, "con": 1.04, "exp": 1.08, "key": Vector3(-0.42, 0.62, -0.55), "sun_dir": Vector3(-0.93, 0.07, -0.36)}

# ---------------------------------------------------------------- shared scatter

const TREES_MIX := [["t:plane", "t:plane", "t:bush"], 9.0, 5.0, 16.0, 0.6, {}]

## Zone defaults: barrier, lamp, apron, terrain shape, scatter layers.
## shape: up_in / up_out = how far the land rises (+) or falls (-) inside / outside the loop,
## cut_in / cut_out = height of the rock face right beside the road, hill = noise amplitude.
const ZONES := {
	"city": {"barrier": "kerb", "lamp": "street", "apron": "pave", "shape": {"hill": 3.0, "up_in": 6.0, "up_out": 2.0},
		"layers": [[["t:plane"], 19.0, 2.6, 3.6, 0.85, {}], [["b:shop"], 17.0, 7.0, 9.5, 0.95, {"face": "road"}],
			[["b:apart"], 20.0, 25.0, 34.0, 0.85, {"face": "road"}], [["u:parked_car_a", "u:parked_car_b", "u:parked_car_c"], 14.0, 2.2, 3.0, 0.3, {"face": "along"}],
			[["b:apart", "u:apartment_day_a", "u:apartment_day_b", "u:apartment_day_c", "u:apartment_day_d"], 26.0, 42.0, 95.0, 0.8, {"face": "road"}],
			[["u:bus_stop"], 140.0, 3.0, 3.6, 0.8, {"face": "road"}]]},
	"downtown": {"barrier": "jersey", "lamp": "modern", "apron": "pave", "shape": {"hill": 0.5},
		"layers": [[["b:office"], 27.0, 11.0, 20.0, 0.85, {"face": "road"}],
			[["u:skyscraper_a", "u:skyscraper_b", "u:skyscraper_c", "u:skyscraper_d", "u:skyscraper_e", "u:skyscraper_f", "u:skyscraper_g", "u:skyscraper_h"], 30.0, 36.0, 100.0, 0.9, {"face": "road"}],
			[["b:tower"], 34.0, 45.0, 130.0, 0.6, {"face": "road"}], [["t:palm"], 15.0, 3.0, 4.0, 0.7, {}],
			[["u:billboard_a", "u:billboard_b", "u:billboard_c"], 130.0, 4.5, 6.0, 0.9, {"face": "road"}]]},
	"neon": {"barrier": "led", "lamp": "modern", "apron": "pave", "shape": {"hill": 0.3},
		"layers": [[["u:neon_block_a", "u:neon_block_b", "u:neon_block_c", "u:neon_block_d", "u:neon_block_e", "b:neon"], 14.0, 6.0, 8.0, 0.98, {"face": "road"}],
			[["b:neon"], 17.0, 24.0, 34.0, 0.9, {"face": "road"}], [["u:skyscraper_a", "u:skyscraper_c", "u:skyscraper_e", "b:tower"], 30.0, 45.0, 110.0, 0.8, {"face": "road"}],
			[["u:neon_sign_v"], 23.0, 2.4, 3.2, 0.7, {"face": "road"}], [["u:vending_box"], 31.0, 2.4, 3.4, 0.7, {"face": "road"}],
			[["u:overhead_wires"], 37.0, 2.0, 2.0, 0.8, {"face": "road"}]]},
	"coast": {"barrier": "sea", "lamp": "street", "apron": "pave", "shape": {"hill": 6.0, "up_in": 14.0, "up_out": -6.0, "sea": true},
		"layers": [[["t:palm"], 21.0, 2.6, 3.4, 0.9, {}], [["b:cafe"], 16.0, 9.0, 13.0, 0.75, {"face": "road", "side": -1}],
			[["b:cafe", "t:cypress", "t:pine"], 14.0, 24.0, 60.0, 0.6, {"side": -1, "face": "road"}],
			[["u:yacht"], 40.0, 16.0, 40.0, 0.7, {"side": 1, "water": true, "face": "along"}],
			[["u:market_stall"], 40.0, 4.5, 6.0, 0.5, {"face": "road", "side": -1}]]},
	"bridge": {"barrier": "bridge", "lamp": "street", "apron": "deck", "shape": {"hill": 4.0, "drop": 26.0}, "layers": []},
	"tunnel": {"barrier": "tunnel", "lamp": "none", "apron": "tunnel", "shape": {"hill": 4.0, "up_in": 14.0, "up_out": 8.0}, "layers": []},
	"hill": {"barrier": "stone", "lamp": "street", "apron": "gravel", "shape": {"hill": 12.0, "up_in": 26.0, "up_out": 6.0},
		"layers": [[["t:cypress", "t:pine", "t:bush", "t:plane"], 4.5, 3.0, 22.0, 0.75, {}], [["t:cypress", "t:pine", "t:pine"], 5.0, 24.0, 70.0, 0.8, {}],
			[["b:house"], 26.0, 12.0, 40.0, 0.75, {"face": "road"}]]},
	"open": {"barrier": "guard", "lamp": "none", "apron": "gravel", "shape": {"hill": 6.0}, "layers": [TREES_MIX]},
	"forest": {"barrier": "guard", "lamp": "none", "apron": "grass", "shape": {"hill": 8.0, "up_in": 14.0, "up_out": 4.0},
		"layers": [[["t:pine", "t:plane", "t:pine"], 4.2, 4.0, 14.0, 0.85, {}], [["t:pine", "t:pine", "t:cypress"], 3.6, 16.0, 45.0, 0.95, {}],
			[["t:pine"], 4.0, 46.0, 90.0, 0.9, {}], [["t:bush"], 4.0, 2.6, 6.0, 0.6, {}]]},
	"meadow": {"barrier": "wood", "lamp": "none", "apron": "grass", "shape": {"hill": 10.0, "up_in": 16.0, "up_out": -8.0},
		"layers": [[["t:bush"], 8.0, 3.0, 14.0, 0.5, {}], [["t:pine", "t:plane"], 13.0, 18.0, 70.0, 0.6, {}],
			[["n:flock_sheep"], 70.0, 7.0, 22.0, 0.8, {}], [["n:hay_bale"], 31.0, 6.0, 20.0, 0.6, {}]]},
	"village": {"barrier": "stone", "lamp": "lantern", "apron": "gravel", "shape": {"hill": 6.0, "up_in": 10.0},
		"layers": [[["b:house"], 14.0, 6.0, 9.0, 0.85, {"face": "road"}], [["b:house"], 17.0, 20.0, 42.0, 0.75, {"face": "road"}],
			[["t:plane", "t:cypress", "t:bush"], 9.0, 3.0, 5.5, 0.45, {}], [["t:pine", "t:plane"], 10.0, 42.0, 80.0, 0.7, {}]]},
	"farm": {"barrier": "wood", "lamp": "none", "apron": "grass", "shape": {"hill": 2.0},
		"layers": [[["n:sunflower_field"], 17.0, 8.0, 14.0, 0.9, {"face": "road"}], [["n:sunflower_field"], 20.0, 25.0, 45.0, 0.7, {"face": "road"}],
			[["n:hay_bale"], 13.0, 6.0, 30.0, 0.5, {}], [["n:barn", "b:farm"], 90.0, 20.0, 40.0, 0.9, {"face": "road"}],
			[["n:tractor"], 120.0, 8.0, 16.0, 0.9, {}], [["n:windmill_old"], 170.0, 30.0, 60.0, 0.9, {"face": "road"}],
			[["t:plane"], 24.0, 4.0, 6.0, 0.7, {}], [["t:plane", "t:bush"], 9.0, 46.0, 110.0, 0.5, {}], [["n:farm_fence"], 6.0, 4.6, 4.6, 0.8, {"face": "along"}],
			[["n:flock_sheep"], 190.0, 14.0, 30.0, 0.9, {}]]},
	"mountain": {"barrier": "guard", "lamp": "none", "apron": "gravel", "shape": {"hill": 14.0, "up_in": 46.0, "up_out": -34.0, "cut_in": 9.0},
		"layers": [[["t:pine", "t:cypress", "t:pine"], 5.5, 4.0, 16.0, 0.6, {"side": 1}], [["t:pine", "t:pine", "t:cypress"], 6.0, 17.0, 50.0, 0.8, {}],
			[["n:boulder", "n:rock_grey"], 17.0, 3.0, 6.0, 0.6, {}], [["n:cliff_grey"], 60.0, 34.0, 70.0, 0.8, {"face": "road", "side": -1}]]},
	"canyon": {"barrier": "guard", "lamp": "none", "apron": "gravel", "shape": {"hill": 8.0, "up_in": 34.0, "up_out": 30.0, "cut_in": 16.0, "cut_out": 13.0},
		"layers": [[["n:boulder", "n:rock_red", "n:dead_tree"], 14.0, 2.8, 6.0, 0.6, {}], [["n:mesa_wall"], 90.0, 45.0, 80.0, 0.8, {"face": "road"}],
			[["n:rock_red"], 22.0, 24.0, 60.0, 0.7, {}]]},
	"desert": {"barrier": "posts", "lamp": "none", "apron": "sand", "shape": {"hill": 9.0, "dunes": true},
		"layers": [[["n:dune"], 36.0, 18.0, 90.0, 0.85, {}], [["n:cactus", "n:dead_tree", "n:boulder"], 26.0, 4.0, 22.0, 0.55, {}],
			[["t:palm"], 70.0, 8.0, 18.0, 0.5, {}]]},
	"ruins": {"barrier": "stone", "lamp": "none", "apron": "gravel", "shape": {"hill": 5.0, "up_in": 12.0},
		"layers": [[["n:ruin_column"], 7.5, 3.4, 4.4, 0.85, {"face": "road"}], [["n:ruin_wall"], 19.0, 8.0, 18.0, 0.8, {"face": "road"}],
			[["n:ruin_theatre"], 150.0, 24.0, 40.0, 1.0, {"face": "road"}], [["n:olive_tree", "t:cypress"], 9.0, 6.0, 40.0, 0.7, {}],
			[["n:ruin_column", "n:boulder"], 13.0, 14.0, 30.0, 0.5, {}]]},
	"snow": {"barrier": "snow", "lamp": "pole", "apron": "snow", "shape": {"hill": 12.0, "up_in": 36.0, "up_out": -18.0, "cut_in": 6.0},
		"layers": [[["n:snow_pine", "n:snow_pine", "t:pine"], 7.0, 4.5, 16.0, 0.65, {}], [["n:snow_pine"], 6.0, 17.0, 60.0, 0.85, {}],
			[["n:snow_bank"], 11.0, 2.8, 4.0, 0.6, {"face": "along"}], [["n:ice_block", "n:boulder"], 37.0, 3.5, 8.0, 0.5, {}],
			[["n:hut_snow"], 80.0, 10.0, 24.0, 0.8, {"face": "road"}]]},
	"jungle": {"barrier": "wood", "lamp": "none", "apron": "grass", "shape": {"hill": 9.0, "up_in": 20.0, "up_out": 4.0},
		"layers": [[["n:fern_clump", "n:banana_plant", "t:bush"], 2.6, 2.8, 7.0, 0.9, {}], [["n:jungle_tree", "t:palm", "n:jungle_tree"], 5.0, 7.0, 20.0, 0.85, {}],
			[["n:jungle_tree", "t:plane"], 4.5, 21.0, 55.0, 0.9, {}], [["n:waterfall"], 190.0, 24.0, 40.0, 0.9, {"face": "road", "side": -1}],
			[["n:bamboo"], 23.0, 4.0, 9.0, 0.6, {}]]},
	"lava": {"barrier": "rock", "lamp": "pole", "apron": "ash", "shape": {"hill": 10.0, "up_in": 26.0, "up_out": 6.0, "cut_in": 5.0, "lava": true},
		"layers": [[["n:lava_rock", "n:basalt_column", "n:dead_tree"], 8.0, 3.0, 9.0, 0.7, {}], [["n:lava_rock"], 11.0, 14.0, 50.0, 0.7, {}]]},
	"harbor": {"barrier": "jersey", "lamp": "modern", "apron": "pave", "shape": {"hill": 0.2, "sea": true, "quay": true},
		"layers": [[["u:container_stack"], 16.0, 7.0, 12.0, 0.8, {"face": "road", "side": -1}], [["u:container_stack", "u:container_single"], 14.0, 22.0, 44.0, 0.75, {"face": "road", "side": -1}],
			[["u:warehouse", "b:warehouse"], 45.0, 48.0, 80.0, 0.9, {"face": "road", "side": -1}], [["u:harbor_crane"], 110.0, 6.0, 8.0, 0.9, {"side": 1, "face": "road"}],
			[["u:gantry_crane"], 140.0, 40.0, 60.0, 0.9, {"side": -1, "face": "road"}], [["u:ship_cargo"], 190.0, 40.0, 80.0, 0.9, {"side": 1, "water": true, "face": "along"}],
			[["u:container_single"], 33.0, 4.0, 5.0, 0.6, {"face": "along"}]]},
	"industrial": {"barrier": "jersey", "lamp": "street", "apron": "pave", "shape": {"hill": 0.6},
		"layers": [[["u:warehouse", "b:warehouse", "u:silo"], 34.0, 9.0, 16.0, 0.85, {"face": "road"}], [["u:tank_farm", "u:pipes", "u:chimney_stack"], 40.0, 26.0, 60.0, 0.8, {"face": "road"}],
			[["u:chimney_stack", "u:water_tower", "u:telecom_mast"], 100.0, 60.0, 110.0, 0.9, {"face": "road"}], [["b:warehouse"], 30.0, 34.0, 80.0, 0.6, {"face": "road"}],
			[["u:container_single"], 29.0, 4.0, 5.5, 0.6, {"face": "along"}], [["u:pipes"], 45.0, 5.0, 7.0, 0.5, {"face": "road"}]]},
	"airport": {"barrier": "jersey", "lamp": "flood", "apron": "tarmac", "shape": {"hill": 0.0},
		"layers": [[["u:runway_light"], 7.0, 2.4, 2.4, 1.0, {}], [["u:flood_light"], 70.0, 9.0, 12.0, 0.95, {"face": "road"}], [["u:hangar", "b:warehouse"], 60.0, 16.0, 26.0, 0.8, {"face": "road"}], [["u:hangar", "b:warehouse"], 75.0, 40.0, 70.0, 0.9, {"face": "road"}],
			[["u:airliner"], 130.0, 30.0, 55.0, 0.9, {}], [["u:jet_small"], 80.0, 16.0, 30.0, 0.7, {}],
			[["u:control_tower"], 400.0, 45.0, 60.0, 1.0, {"face": "road"}], [["u:radar"], 260.0, 35.0, 60.0, 0.8, {}]]},
	"circuit": {"barrier": "circuit", "lamp": "flood", "apron": "runoff", "shape": {"hill": 2.0},
		"layers": [[["u:flood_light"], 120.0, 10.0, 14.0, 0.9, {"face": "road"}], [["u:grandstand"], 55.0, 12.0, 14.0, 0.9, {"face": "road", "side": 1}], [["u:catch_fence"], 8.0, 4.2, 4.2, 1.0, {"face": "road"}],
			[["u:tyre_wall"], 7.0, 3.0, 3.0, 0.45, {"face": "road"}], [["u:marshal_post"], 110.0, 5.0, 6.0, 0.9, {"face": "road"}],
			[["u:pit_building"], 420.0, 12.0, 16.0, 1.0, {"face": "road", "side": -1}], [["u:billboard_a", "u:billboard_b", "u:billboard_c"], 60.0, 6.0, 9.0, 0.7, {"face": "road", "side": -1}],
			[["t:plane", "t:cypress"], 11.0, 34.0, 80.0, 0.7, {}], [["u:podium"], 600.0, 10.0, 12.0, 1.0, {"face": "road", "side": -1}]]},
}

# ---------------------------------------------------------------- themes

## ground: two colours mixed by noise; rock: steep faces; strata: canyon bands; sea: water level
## (null = no sea); horizon: distant ring; zones: per-zone overrides merged over ZONES.
const THEMES := {
	"bogaz": {"ground": [Color(0.17, 0.23, 0.17), Color(0.22, 0.27, 0.18)], "rock": Color(0.33, 0.29, 0.28)},
	"istanbul_gunduz": {"ground": [Color(0.30, 0.42, 0.22), Color(0.40, 0.46, 0.26)], "rock": Color(0.52, 0.48, 0.42), "sea": 1.6,
		"walls": [Color(0.93, 0.80, 0.64), Color(0.86, 0.55, 0.45), Color(0.95, 0.90, 0.76), Color(0.64, 0.74, 0.86), Color(0.90, 0.70, 0.38), Color(0.62, 0.78, 0.66)],
		"house": "house", "roof": Color(0.66, 0.24, 0.14), "crosswalks": true,
		"horizon": {"kind": "city", "col": Color(0.46, 0.50, 0.56), "h": 55.0}, "landmarks": ["mosques", "tower"],
		"zones": {"coast": {"layers_add": [[["u:pier"], 160.0, 9.0, 10.0, 0.9, {"side": 1, "face": "road", "water": true}]]}}},
	"kapadokya": {"ground": [Color(0.70, 0.49, 0.29), Color(0.80, 0.62, 0.40)], "rock": Color(0.72, 0.48, 0.32), "strata": [Color(0.80, 0.62, 0.42), Color(0.62, 0.34, 0.22), Color(0.86, 0.72, 0.52), Color(0.55, 0.28, 0.20)],
		"house": "cave", "walls": [Color(0.93, 0.76, 0.54), Color(0.86, 0.64, 0.44)], "road": Vector3(1.15, 1.04, 0.95), "drift": Color(0.62, 0.45, 0.27), "drift_amt": 0.5,
		"sky": {"gunduz": {"hor_a": Vector3(0.78, 0.70, 0.62), "fog": Color(0.74, 0.62, 0.50), "amb": Color(0.62, 0.66, 0.84)}},
		"horizon": {"kind": "chimneys", "col": Color(0.66, 0.48, 0.40), "h": 75.0}, "landmarks": ["balloons", "fairy"],
		"zones": {
			"canyon": {"shape": {"cut_in": 8.0, "cut_out": 6.0, "up_in": 20.0, "up_out": 16.0, "hill": 8.0},
				"layers": [[["n:fairy_chimney", "n:fairy_chimney", "n:fairy_cluster"], 9.0, 4.0, 14.0, 0.7, {}], [["n:fairy_cluster", "n:fairy_chimney"], 14.0, 18.0, 60.0, 0.85, {}],
					[["n:rock_red", "n:boulder"], 16.0, 2.8, 5.0, 0.5, {}], [["t:cypress", "t:bush"], 21.0, 5.0, 20.0, 0.6, {}]]},
			"village": {"layers_add": [[["n:fairy_cluster", "n:fairy_chimney"], 22.0, 24.0, 70.0, 0.8, {}]]},
			"open": {"layers": [[["n:fairy_chimney", "n:fairy_cluster"], 11.0, 8.0, 40.0, 0.8, {}], [["n:fairy_cluster", "n:fairy_chimney"], 18.0, 40.0, 90.0, 0.8, {}], [["t:bush", "t:cypress"], 8.0, 3.5, 30.0, 0.55, {}], [["n:boulder"], 30.0, 3.0, 8.0, 0.5, {}]]}}},
	"toros": {"ground": [Color(0.36, 0.36, 0.18), Color(0.52, 0.42, 0.24)], "rock": Color(0.70, 0.62, 0.52), "strata": [Color(0.76, 0.69, 0.58), Color(0.62, 0.52, 0.42), Color(0.82, 0.74, 0.62)],
		"house": "house", "walls": [Color(0.92, 0.86, 0.74), Color(0.84, 0.66, 0.50)],
		"horizon": {"kind": "mountains", "col": Color(0.30, 0.28, 0.34), "h": 190.0, "cap": Color(0.75, 0.62, 0.58)},
		"landmarks": []},
	"karadeniz": {"ground": [Color(0.14, 0.46, 0.13), Color(0.28, 0.58, 0.18)], "rock": Color(0.36, 0.40, 0.34), "house": "yayla", "roof": Color(0.30, 0.20, 0.16),
		"walls": [Color(0.55, 0.36, 0.22), Color(0.66, 0.46, 0.28), Color(0.46, 0.30, 0.20)],
		"sky": {"gunduz": {"fog": Color(0.55, 0.64, 0.66), "fog_d": 0.0012, "cloud_dark": Vector3(0.2, 0.25, 0.32)}},
		"horizon": {"kind": "mountains", "col": Color(0.10, 0.24, 0.18), "h": 170.0}, "landmarks": ["mist"],
		"zones": {"forest": {"shape": {"hill": 12.0, "up_in": 34.0, "up_out": -20.0, "cut_in": 5.0}, "layers_add": [[["n:waterfall"], 260.0, 30.0, 40.0, 0.9, {"face": "road", "side": -1}], [["n:fern_clump"], 7.0, 2.8, 5.0, 0.6, {}]]},
			"village": {"layers_add": [[["n:wooden_house_yayla"], 34.0, 10.0, 26.0, 0.9, {"face": "road"}], [["n:tea_terrace"], 18.0, 8.0, 30.0, 0.7, {"face": "road"}], [["n:beehive"], 60.0, 5.0, 9.0, 0.7, {}]]},
			"meadow": {"layers_add": [[["n:wooden_house_yayla"], 90.0, 20.0, 45.0, 0.9, {"face": "road"}], [["n:tea_terrace"], 30.0, 14.0, 40.0, 0.6, {"face": "road"}], [["n:stone_bridge_small"], 300.0, 20.0, 30.0, 1.0, {}]]}}},
	"ege": {"ground": [Color(0.50, 0.50, 0.26), Color(0.70, 0.60, 0.36)], "rock": Color(0.84, 0.78, 0.66), "sea": 2.0, "water": Vector3(0.004, 0.10, 0.20),
		"house": "aegean", "roof": Color(0.72, 0.30, 0.16), "walls": [Color(1.0, 0.98, 0.93), Color(0.96, 0.96, 0.98), Color(1.0, 0.94, 0.84)],
		"sky": {"gunduz": {"mid_col": Vector3(0.09, 0.34, 0.80), "top_col": Vector3(0.015, 0.13, 0.55), "amb": Color(0.58, 0.70, 0.95)}},
		"horizon": {"kind": "islands", "col": Color(0.38, 0.42, 0.45), "h": 90.0}, "landmarks": ["lighthouse", "windmills"],
		"zones": {"coast": {"shape": {"hill": 8.0, "up_in": 18.0, "up_out": -6.0, "sea": true}, "layers_add": [[["n:olive_tree"], 11.0, 4.0, 40.0, 0.6, {"side": -1}]]},
			"village": {"layers_add": [[["n:olive_tree"], 12.0, 4.0, 30.0, 0.6, {}], [["n:windmill_old"], 130.0, 24.0, 40.0, 0.9, {"face": "road"}]]}}},
	"dubai_col": {"ground": [Color(0.86, 0.60, 0.33), Color(0.95, 0.73, 0.43)], "rock": Color(0.72, 0.45, 0.26), "house": "adobe", "walls": [Color(0.92, 0.76, 0.54)],
		"road": Vector3(1.05, 1.0, 0.95), "drift": Color(0.70, 0.47, 0.24), "drift_amt": 0.85, "tower_tint": [Color(0.80, 0.86, 0.95), Color(0.95, 0.82, 0.62), Color(0.70, 0.80, 0.90)],
		"sky": {"aksam": {"hor_a": Vector3(0.90, 0.46, 0.24), "hor_b": Vector3(1.9, 0.85, 0.20), "fog": Color(0.80, 0.45, 0.28), "amb": Color(0.68, 0.55, 0.66), "sun": Color(1.0, 0.70, 0.40), "sun_e": 1.7}},
		"horizon": {"kind": "dunes", "col": Color(0.66, 0.40, 0.25), "h": 40.0}, "landmarks": ["city_far"],
		"zones": {"open": {"apron": "sand", "barrier": "posts", "shape": {"hill": 6.0, "dunes": true}, "layers": [[["n:dune"], 45.0, 20.0, 90.0, 0.8, {}], [["t:palm"], 14.0, 4.0, 10.0, 0.7, {}], [["u:gas_station"], 300.0, 14.0, 20.0, 1.0, {"face": "road"}], [["u:billboard_a", "u:billboard_b"], 130.0, 7.0, 10.0, 0.9, {"face": "road"}], [["u:telecom_mast", "u:water_tower"], 220.0, 40.0, 70.0, 0.9, {}]]}}},
	"dubai_marina": {"ground": [Color(0.24, 0.22, 0.22), Color(0.30, 0.27, 0.25)], "rock": Color(0.35, 0.32, 0.30), "sea": 0.8, "house": "office",
		"walls": [Color(0.80, 0.88, 1.0), Color(0.95, 0.86, 0.70)], "tower_tint": [Color(0.70, 0.84, 1.0), Color(0.85, 0.75, 1.0), Color(0.70, 1.0, 0.95)], "crosswalks": true,
		"sky": {"gece": {"town_glow": Vector3(0.10, 0.055, 0.10), "night_lo": Vector3(0.075, 0.07, 0.22), "fog": Color(0.06, 0.05, 0.16), "fill": Color(0.9, 0.4, 0.9), "fill_e": 0.28}},
		"horizon": {"kind": "city", "col": Color(0.10, 0.10, 0.20), "h": 120.0}, "landmarks": ["sky_icons", "ferris"],
		"zones": {"downtown": {"barrier": "led", "shape": {"hill": 0.3}, "layers_add": [[["u:yacht"], 60.0, 20.0, 50.0, 0.6, {"water": true, "face": "along"}]]},
			"harbor": {"layers": [[["u:yacht"], 13.0, 14.0, 34.0, 0.85, {"side": 1, "water": true, "face": "along"}], [["u:pier"], 45.0, 10.0, 11.0, 0.9, {"side": 1, "face": "road", "water": true}],
				[["t:palm"], 11.0, 3.0, 4.5, 0.9, {}], [["b:office", "b:cafe"], 24.0, 9.0, 14.0, 0.8, {"face": "road", "side": -1}],
				[["u:skyscraper_b", "u:skyscraper_d", "u:skyscraper_f", "b:tower"], 30.0, 34.0, 80.0, 0.85, {"face": "road", "side": -1}]]},
			"bridge": {"bridge": "cable"}}},
	"tokyo": {"ground": [Color(0.16, 0.16, 0.19), Color(0.20, 0.19, 0.22)], "rock": Color(0.25, 0.23, 0.25), "house": "neon", "crosswalks": true,
		"walls": [Color(0.56, 0.54, 0.66), Color(0.70, 0.56, 0.60), Color(0.50, 0.62, 0.72), Color(0.74, 0.70, 0.64)],
		"sky": {"gece": {"town_glow": Vector3(0.16, 0.045, 0.12), "night_lo": Vector3(0.10, 0.05, 0.19), "fog": Color(0.09, 0.05, 0.16), "fill": Color(1.0, 0.3, 0.8), "fill_e": 0.32}},
		"horizon": {"kind": "city", "col": Color(0.11, 0.08, 0.20), "h": 110.0}, "landmarks": ["needle"],
		"zones": {"downtown": {"barrier": "led", "layers_add": [[["u:neon_sign_v"], 34.0, 3.0, 4.0, 0.7, {"face": "road"}], [["b:neon"], 19.0, 7.0, 10.0, 0.7, {"face": "road"}]]}}},
	"japon_dag": {"ground": [Color(0.38, 0.30, 0.13), Color(0.55, 0.33, 0.14)], "rock": Color(0.46, 0.42, 0.40), "house": "japan", "roof": Color(0.20, 0.24, 0.30),
		"walls": [Color(0.94, 0.90, 0.80), Color(0.60, 0.40, 0.28)], "leaf_tint": Color(1.6, 0.80, 0.42), "strata": [Color(0.50, 0.46, 0.44), Color(0.38, 0.34, 0.34), Color(0.58, 0.52, 0.48)],
		"sky": {"aksam": {"hor_a": Vector3(0.85, 0.42, 0.36), "low_a": Vector3(0.40, 0.26, 0.46), "fog": Color(0.62, 0.34, 0.36)}},
		"horizon": {"kind": "mountains", "col": Color(0.26, 0.20, 0.30), "h": 160.0, "cone": true}, "landmarks": [],
		"zones": {
			"mountain": {"layers": [[["n:maple_red", "n:maple_orange", "n:maple_red"], 6.5, 3.6, 12.0, 0.75, {}], [["n:maple_orange", "n:maple_red", "t:pine"], 6.0, 16.0, 55.0, 0.85, {}],
				[["n:bamboo"], 17.0, 3.2, 6.0, 0.5, {}], [["n:stone_lantern"], 45.0, 2.8, 3.2, 0.8, {"face": "road"}], [["n:boulder", "n:rock_grey"], 33.0, 3.0, 6.0, 0.5, {}]]},
			"forest": {"layers": [[["n:bamboo"], 2.6, 3.4, 9.0, 0.95, {}], [["n:maple_red", "n:maple_orange", "n:bamboo"], 3.8, 8.0, 18.0, 0.9, {}], [["t:pine", "n:maple_red", "n:bamboo", "t:pine"], 3.2, 20.0, 46.0, 0.95, {}], [["t:pine", "n:maple_orange"], 4.0, 47.0, 90.0, 0.9, {}], [["t:bush"], 5.0, 2.8, 5.0, 0.7, {}],
				[["n:torii_like_gate"], 150.0, 0.0, 0.0, 1.0, {"span": true}], [["n:stone_lantern"], 24.0, 2.8, 3.2, 0.8, {"face": "road"}]]},
			"village": {"layers_add": [[["n:maple_red", "n:maple_orange"], 13.0, 4.0, 7.0, 0.7, {}], [["n:stone_lantern"], 17.0, 2.8, 3.2, 0.8, {"face": "road"}],
				[["n:torii_like_gate"], 260.0, 0.0, 0.0, 1.0, {"span": true}], [["n:tea_terrace"], 26.0, 16.0, 40.0, 0.6, {"face": "road"}]]}}},
	"alp": {"ground": [Color(0.90, 0.93, 0.98), Color(0.80, 0.86, 0.95)], "rock": Color(0.40, 0.42, 0.50), "house": "chalet", "roof": Color(0.93, 0.95, 1.0), "snow": 1.0,
		"walls": [Color(0.62, 0.40, 0.24), Color(0.94, 0.90, 0.82), Color(0.50, 0.30, 0.20)],
		"sky": {"gunduz": {"mid_col": Vector3(0.10, 0.33, 0.78), "top_col": Vector3(0.015, 0.11, 0.50), "sun_e": 1.25, "amb_e": 0.62, "exp": 0.9, "fog": Color(0.60, 0.70, 0.84)}},
		"horizon": {"kind": "mountains", "col": Color(0.30, 0.36, 0.50), "h": 280.0, "cap": Color(0.95, 0.97, 1.0), "sharp": true},
		"landmarks": [],
		"zones": {"village": {"apron": "snow", "barrier": "wood", "shape": {"hill": 8.0, "up_in": 22.0, "up_out": -12.0},
			"layers": [[["b:house"], 15.0, 6.0, 10.0, 0.85, {"face": "road"}], [["n:hut_snow", "b:house"], 20.0, 20.0, 40.0, 0.75, {"face": "road"}],
				[["n:snow_pine"], 8.0, 24.0, 70.0, 0.8, {}], [["n:snow_pine", "t:pine"], 17.0, 3.6, 5.0, 0.6, {}], [["n:snow_bank"], 13.0, 2.6, 3.6, 0.6, {"face": "along"}]]}}},
	"kutup": {"ground": [Color(0.86, 0.92, 1.0), Color(0.72, 0.82, 0.95)], "rock": Color(0.45, 0.58, 0.74), "house": "polar", "roof": Color(0.92, 0.95, 1.0), "snow": 1.0, "sea": 5.0, "water": Vector3(0.002, 0.03, 0.07),
		"walls": [Color(0.85, 0.25, 0.18), Color(0.95, 0.62, 0.12), Color(0.20, 0.45, 0.62)], "aurora": 1.0,
		"sky": {"gece": {"night_lo": Vector3(0.035, 0.11, 0.17), "amb": Color(0.30, 0.52, 0.72), "amb_e": 1.1, "sun_e": 0.8, "fog": Color(0.04, 0.11, 0.17), "fill": Color(0.25, 0.95, 0.65), "fill_e": 0.3, "town_glow": Vector3(0.0, 0.02, 0.02)}},
		"horizon": {"kind": "mountains", "col": Color(0.34, 0.46, 0.64), "h": 120.0, "cap": Color(0.86, 0.93, 1.0), "sharp": true},
		"landmarks": ["icebergs"],
		"zones": {
			"snow": {"lamp": "pole", "shape": {"hill": 8.0, "up_in": 18.0, "up_out": 4.0, "cut_in": 3.5},
				"layers": [[["n:ice_block"], 10.0, 3.5, 9.0, 0.7, {}], [["n:ice_block", "n:iceberg"], 26.0, 18.0, 60.0, 0.8, {}], [["n:snow_bank"], 8.0, 2.6, 3.6, 0.7, {"face": "along"}],
					[["n:hut_snow"], 55.0, 8.0, 18.0, 0.8, {"face": "road"}], [["n:snow_pine"], 9.0, 14.0, 70.0, 0.5, {}]]},
			"open": {"apron": "snow", "barrier": "snow", "lamp": "pole", "shape": {"hill": 4.0},
				"layers": [[["n:snow_pine"], 12.0, 9.0, 60.0, 0.55, {}], [["n:hut_snow", "b:house"], 34.0, 9.0, 22.0, 0.8, {"face": "road"}], [["n:ice_block"], 15.0, 4.0, 30.0, 0.5, {}],
					[["u:wind_turbine"], 180.0, 60.0, 90.0, 1.0, {"face": "road"}], [["n:snow_bank"], 10.0, 2.6, 3.6, 0.6, {"face": "along"}]]},
			"harbor": {"apron": "snow", "barrier": "snow", "layers": [[["n:iceberg"], 40.0, 30.0, 110.0, 0.9, {"side": 1, "water": true}], [["n:ice_block"], 11.0, 10.0, 22.0, 0.7, {"side": 1, "water": true}],
				[["u:ship_cargo"], 250.0, 45.0, 70.0, 0.9, {"side": 1, "water": true, "face": "along"}], [["b:house", "n:hut_snow"], 16.0, 7.0, 14.0, 0.85, {"side": -1, "face": "road"}],
				[["u:container_single"], 23.0, 4.0, 6.0, 0.6, {"face": "along", "side": -1}], [["u:harbor_crane"], 150.0, 7.0, 9.0, 0.9, {"side": 1, "face": "road"}]]}}},
	"kanyon": {"ground": [Color(0.74, 0.38, 0.22), Color(0.86, 0.53, 0.30)], "rock": Color(0.72, 0.33, 0.20), "strata": [Color(0.80, 0.38, 0.22), Color(0.93, 0.62, 0.38), Color(0.62, 0.24, 0.17), Color(0.86, 0.50, 0.28), Color(0.96, 0.76, 0.55)],
		"house": "adobe", "walls": [Color(0.90, 0.64, 0.42)], "road": Vector3(1.08, 0.98, 0.92), "drift": Color(0.60, 0.30, 0.18), "drift_amt": 0.55,
		"sky": {"gunduz": {"hor_a": Vector3(0.74, 0.68, 0.66), "fog": Color(0.78, 0.56, 0.44), "mid_col": Vector3(0.08, 0.32, 0.78), "amb": Color(0.60, 0.62, 0.84)}},
		"horizon": {"kind": "mesa", "col": Color(0.55, 0.24, 0.18), "h": 110.0}, "landmarks": [],
		"zones": {"canyon": {"shape": {"cut_in": 24.0, "cut_out": 18.0, "up_in": 46.0, "up_out": 36.0, "hill": 8.0},
				"layers_add": [[["n:arch_rock"], 330.0, 0.0, 0.0, 1.0, {"span": true}]]},
			"desert": {"barrier": "posts", "shape": {"hill": 4.0, "up_in": 8.0}, "layers": [[["n:rock_red", "n:boulder"], 13.0, 4.0, 18.0, 0.7, {}], [["n:cactus", "n:cactus", "n:dead_tree"], 9.0, 4.0, 26.0, 0.6, {}],
				[["n:mesa_wall"], 80.0, 60.0, 110.0, 0.85, {"face": "road"}], [["n:rock_red"], 18.0, 24.0, 70.0, 0.7, {}], [["u:gas_station"], 500.0, 14.0, 20.0, 1.0, {"face": "road"}]]},
			"bridge": {"bridge": "overarch", "shape": {"hill": 4.0, "drop": 36.0}}}},
	"sahra": {"ground": [Color(0.90, 0.66, 0.34), Color(0.98, 0.80, 0.46)], "rock": Color(0.78, 0.52, 0.28), "house": "adobe", "roof": Color(0.75, 0.55, 0.32),
		"walls": [Color(0.90, 0.68, 0.42), Color(0.95, 0.80, 0.56)], "road": Vector3(1.1, 1.02, 0.92), "drift": Color(0.78, 0.55, 0.26), "drift_amt": 1.0,
		"sky": {"gunduz": {"hor_a": Vector3(0.95, 0.74, 0.46), "low_a": Vector3(0.60, 0.62, 0.70), "fog": Color(0.90, 0.66, 0.38), "sun_e": 1.7, "amb": Color(0.66, 0.62, 0.74)}},
		"horizon": {"kind": "dunes", "col": Color(0.78, 0.50, 0.26), "h": 70.0}, "landmarks": [],
		"zones": {"desert": {"shape": {"hill": 14.0, "dunes": true}, "layers": [[["n:dune"], 24.0, 14.0, 100.0, 0.9, {}], [["n:dead_tree", "n:boulder", "n:cactus"], 34.0, 4.0, 18.0, 0.6, {}], [["n:rock_red"], 60.0, 20.0, 60.0, 0.6, {}]]},
			"ruins": {"apron": "sand", "layers_add": [[["n:dune"], 45.0, 34.0, 90.0, 0.8, {}]]},
			"village": {"apron": "sand", "layers_add": [[["t:palm"], 7.0, 3.6, 16.0, 0.7, {}], [["u:market_stall"], 21.0, 3.2, 4.0, 0.8, {"face": "road"}]]}}},
	"tropik": {"ground": [Color(0.09, 0.36, 0.13), Color(0.25, 0.50, 0.15)], "rock": Color(0.40, 0.40, 0.30), "sea": 2.4, "water": Vector3(0.0, 0.22, 0.24), "beach": Color(0.98, 0.88, 0.62),
		"house": "stilt", "roof": Color(0.55, 0.40, 0.18), "walls": [Color(0.70, 0.52, 0.30), Color(0.35, 0.70, 0.72), Color(0.95, 0.62, 0.42)],
		"sky": {"gunduz": {"mid_col": Vector3(0.06, 0.38, 0.82), "hor_a": Vector3(0.50, 0.80, 0.86), "fog": Color(0.50, 0.72, 0.80), "sun_e": 1.65}},
		"horizon": {"kind": "islands", "col": Color(0.12, 0.34, 0.24), "h": 130.0}, "landmarks": [],
		"zones": {"coast": {"barrier": "wood", "lamp": "none", "apron": "sand", "shape": {"hill": 6.0, "up_in": 14.0, "up_out": -5.0, "sea": true},
			"layers": [[["t:palm"], 7.0, 3.0, 8.0, 0.85, {}], [["t:palm", "n:jungle_tree"], 6.0, 14.0, 50.0, 0.8, {"side": -1}], [["n:bamboo_hut"], 34.0, 8.0, 14.0, 0.85, {"face": "road", "side": -1}],
				[["n:fern_clump", "t:bush", "n:banana_plant"], 4.0, 3.0, 7.0, 0.85, {}], [["t:palm", "n:jungle_tree", "t:bush"], 7.0, 51.0, 100.0, 0.8, {"side": -1}], [["u:yacht"], 80.0, 24.0, 60.0, 0.7, {"side": 1, "water": true, "face": "along"}]]},
			"village": {"apron": "sand", "barrier": "wood", "layers_add": [[["t:palm", "n:banana_plant"], 8.0, 3.0, 20.0, 0.8, {}], [["n:bamboo_hut"], 22.0, 10.0, 24.0, 0.8, {"face": "road"}]]}}},
	"volkan": {"ground": [Color(0.17, 0.14, 0.14), Color(0.27, 0.19, 0.16)], "rock": Color(0.20, 0.15, 0.15), "strata": [Color(0.24, 0.17, 0.16), Color(0.14, 0.11, 0.12), Color(0.34, 0.20, 0.15)],
		"sea": 8.0, "water": Vector3(0.008, 0.015, 0.03), "house": "polar", "road": Vector3(0.95, 0.9, 0.9), "drift": Color(0.16, 0.11, 0.10), "drift_amt": 0.5,
		"sky": {"aksam": {"hor_a": Vector3(0.45, 0.10, 0.07), "hor_b": Vector3(1.5, 0.30, 0.03), "low_a": Vector3(0.14, 0.06, 0.09), "mid_col": Vector3(0.05, 0.030, 0.060), "top_col": Vector3(0.012, 0.010, 0.025),
			"cloud_dark": Vector3(0.03, 0.02, 0.03), "lit_a": Vector3(0.50, 0.10, 0.05), "lit_b": Vector3(1.6, 0.40, 0.08), "fog": Color(0.30, 0.09, 0.08), "fog_d": 0.0011, "sun": Color(1.0, 0.60, 0.42), "amb": Color(0.52, 0.48, 0.64), "fill": Color(0.95, 0.52, 0.34), "fill_e": 0.45, "amb_e": 1.25, "exp": 1.15}},
		"horizon": {"kind": "mountains", "col": Color(0.12, 0.07, 0.09), "h": 130.0, "sharp": true}, "landmarks": ["volcano"],
		"zones": {"coast": {"barrier": "rock", "lamp": "pole", "apron": "ash", "shape": {"hill": 6.0, "up_in": 18.0, "up_out": -6.0, "sea": true, "lava": true},
			"layers": [[["n:basalt_column"], 8.0, 3.5, 8.0, 0.75, {}], [["n:lava_rock"], 10.0, 12.0, 45.0, 0.7, {"side": -1}], [["n:dead_tree"], 19.0, 4.0, 20.0, 0.6, {}]]}}},
	"liman": {"ground": [Color(0.24, 0.24, 0.25), Color(0.30, 0.29, 0.28)], "rock": Color(0.34, 0.32, 0.30), "sea": 1.8, "house": "warehouse",
		"walls": [Color(0.68, 0.38, 0.28), Color(0.44, 0.52, 0.62), Color(0.72, 0.70, 0.64)],
		"sky": {"gece": {"town_glow": Vector3(0.11, 0.065, 0.02), "fill": Color(1.0, 0.6, 0.25), "fill_e": 0.25}},
		"horizon": {"kind": "city", "col": Color(0.08, 0.09, 0.16), "h": 60.0}, "landmarks": ["cranes_far"],
		"zones": {"industrial": {"barrier": "kerb"}}},
	"havaalani": {"ground": [Color(0.20, 0.30, 0.16), Color(0.28, 0.33, 0.20)], "rock": Color(0.34, 0.32, 0.30), "house": "warehouse",
		"walls": [Color(0.80, 0.82, 0.86), Color(0.60, 0.66, 0.74)],
		"sky": {"gece": {"town_glow": Vector3(0.09, 0.07, 0.05), "sun_e": 1.0, "amb_e": 1.35, "exp": 1.18, "amb": Color(0.34, 0.42, 0.68)}},
		"horizon": {"kind": "city", "col": Color(0.07, 0.09, 0.17), "h": 45.0}, "landmarks": ["plane_sky"],
		"zones": {"open": {"barrier": "jersey", "lamp": "flood", "apron": "tarmac", "layers": [[["u:runway_light"], 9.0, 2.4, 2.4, 1.0, {}], [["u:airliner"], 90.0, 24.0, 50.0, 0.8, {}], [["u:jet_small"], 70.0, 14.0, 26.0, 0.7, {}], [["u:telecom_mast", "u:radar"], 200.0, 50.0, 80.0, 0.9, {}], [["u:hangar", "b:warehouse"], 95.0, 55.0, 90.0, 0.8, {"face": "road"}]]}}},
	"ring": {"ground": [Color(0.22, 0.46, 0.16), Color(0.33, 0.54, 0.20)], "rock": Color(0.46, 0.42, 0.34), "house": "office", "kerb_b": Vector3(0.75, 0.75, 0.72),
		"horizon": {"kind": "mountains", "col": Color(0.22, 0.34, 0.34), "h": 90.0}, "landmarks": ["balloons_few"],
		"zones": {"forest": {"barrier": "circuit"}}},
	"ring_gece": {"ground": [Color(0.18, 0.28, 0.18), Color(0.24, 0.30, 0.20)], "rock": Color(0.34, 0.30, 0.30), "sea": 2.2, "house": "office", "kerb_a": Vector3(0.02, 0.12, 0.65), "kerb_b": Vector3(0.75, 0.55, 0.02),
		"walls": [Color(0.85, 0.80, 0.75), Color(0.70, 0.75, 0.90)],
		"sky": {"gece": {"sun_e": 0.85, "amb_e": 1.15, "town_glow": Vector3(0.05, 0.05, 0.11)}},
		"horizon": {"kind": "city", "col": Color(0.08, 0.10, 0.20), "h": 75.0}, "landmarks": ["ferris", "lighthouse"],
		"zones": {"circuit": {"barrier": "circuit_led"}, "coast": {"barrier": "circuit_led"}}},
	"metropol": {"ground": [Color(0.30, 0.34, 0.24), Color(0.40, 0.40, 0.34)], "rock": Color(0.46, 0.43, 0.40), "sea": 6.0, "water": Vector3(0.006, 0.055, 0.09), "house": "office", "crosswalks": true,
		"walls": [Color(0.86, 0.66, 0.50), Color(0.90, 0.88, 0.82), Color(0.66, 0.40, 0.32), Color(0.62, 0.74, 0.86)], "tower_tint": [Color(0.75, 0.90, 1.0), Color(1.0, 0.92, 0.75), Color(0.85, 0.85, 0.90)],
		"horizon": {"kind": "city", "col": Color(0.36, 0.45, 0.58), "h": 150.0}, "landmarks": ["sky_icons", "stadium"],
		"zones": {"downtown": {"lamp": "street", "layers_add": [[["t:plane"], 17.0, 2.8, 3.6, 0.8, {}], [["u:parked_car_a", "u:parked_car_b"], 26.0, 2.2, 3.0, 0.4, {"face": "along"}], [["u:roadworks"], 400.0, 3.0, 3.4, 0.9, {"face": "along"}]]},
			"bridge": {"bridge": "cable"}}},
	"ova": {"ground": [Color(0.55, 0.56, 0.18), Color(0.80, 0.64, 0.24)], "rock": Color(0.56, 0.48, 0.32), "house": "farm", "roof": Color(0.66, 0.22, 0.12),
		"walls": [Color(0.96, 0.90, 0.76), Color(0.82, 0.46, 0.34), Color(0.90, 0.78, 0.55)],
		"sky": {"gunduz": {"hor_b": Vector3(1.05, 0.95, 0.70), "sun": Color(1.0, 0.91, 0.72), "fog": Color(0.62, 0.66, 0.66)}},
		"horizon": {"kind": "hills", "col": Color(0.34, 0.38, 0.24), "h": 60.0}, "landmarks": ["balloons_few", "turbines"],
		"zones": {"village": {"layers_add": [[["n:hay_bale", "n:beehive"], 22.0, 3.6, 8.0, 0.6, {}], [["n:sunflower_field"], 30.0, 30.0, 60.0, 0.7, {"face": "road"}]]},
			"forest": {"layers": [[["t:plane", "t:plane", "t:bush"], 4.5, 4.0, 16.0, 0.8, {}], [["t:plane", "t:cypress"], 4.5, 18.0, 55.0, 0.85, {}], [["n:hay_bale"], 40.0, 5.0, 10.0, 0.5, {}]]}}},
}

## Theme with its sky presets ready and zone tables merged over the defaults.
## Asphalt per theme: [colour multiplier, repair patches 0..1, drift colour, drift amount].
const ASPHALT := {
	"istanbul_gunduz": [Vector3(1.02, 0.98, 0.94), 0.8, null, 0.0],
	"kapadokya": [Vector3(1.30, 1.14, 0.98), 0.3, Color(0.70, 0.52, 0.32), 0.65],
	"toros": [Vector3(1.10, 1.02, 0.92), 0.45, Color(0.55, 0.42, 0.26), 0.3],
	"karadeniz": [Vector3(0.82, 0.86, 0.86), 0.5, Color(0.16, 0.22, 0.08), 0.25],
	"ege": [Vector3(1.16, 1.10, 1.00), 0.75, Color(0.80, 0.70, 0.50), 0.3],
	"dubai_col": [Vector3(1.38, 1.18, 0.96), 0.0, Color(0.74, 0.50, 0.26), 0.9],
	"dubai_marina": [Vector3(0.95, 0.95, 1.00), 0.0, null, 0.0],
	"tokyo": [Vector3(0.80, 0.82, 0.92), 0.25, null, 0.0],
	"japon_dag": [Vector3(0.90, 0.88, 0.90), 0.2, Color(0.55, 0.20, 0.14), 0.22],
	"alp": [Vector3(0.90, 0.94, 1.04), 0.15, null, 0.0],
	"kutup": [Vector3(0.95, 1.02, 1.14), 0.0, null, 0.0],
	"kanyon": [Vector3(1.28, 1.02, 0.88), 0.2, Color(0.66, 0.30, 0.16), 0.7],
	"sahra": [Vector3(1.45, 1.22, 0.95), 0.0, Color(0.84, 0.60, 0.30), 1.0],
	"tropik": [Vector3(1.05, 1.02, 0.96), 0.45, Color(0.86, 0.74, 0.50), 0.45],
	"volkan": [Vector3(0.62, 0.56, 0.55), 0.2, Color(0.12, 0.08, 0.08), 0.6],
	"liman": [Vector3(0.88, 0.88, 0.90), 0.9, null, 0.0],
	"havaalani": [Vector3(1.20, 1.20, 1.22), 0.35, null, 0.0],
	"ring": [Vector3(0.90, 0.90, 0.92), 0.0, null, 0.0],
	"ring_gece": [Vector3(0.85, 0.85, 0.95), 0.0, null, 0.0],
	"metropol": [Vector3(0.95, 0.96, 1.00), 0.35, null, 0.0],
	"ova": [Vector3(1.14, 1.06, 0.92), 0.6, Color(0.62, 0.50, 0.24), 0.35],
}

static func get_theme(id: String) -> Dictionary:
	var src: Dictionary = THEMES.get(id, THEMES.bogaz)
	var th := src.duplicate(true)
	th.id = id if THEMES.has(id) else "bogaz"
	var zones := ZONES.duplicate(true)
	var over: Dictionary = src.get("zones", {})
	for z: String in over:
		var o: Dictionary = over[z]
		var d: Dictionary = zones[z]
		for k: String in o:
			if k == "layers_add":
				d.layers = (d.layers as Array) + (o[k] as Array)
			else:
				d[k] = o[k]
	th.zones = zones
	if ASPHALT.has(th.id):
		var a: Array = ASPHALT[th.id]
		th.road = a[0]
		th.patches = a[1]
		if a[2] != null:
			th.drift = a[2]
			th.drift_amt = a[3]
	return th

## Sky, light and fog of one theme at "gunduz" | "aksam" | "gece".
static func conditions(id: String, tod: String) -> Dictionary:
	var base: Dictionary = {"gunduz": DAY, "aksam": EVE, "gece": NIGHT}.get(tod, EVE)
	var p := base.duplicate()
	var src: Dictionary = THEMES.get(id, {})
	var o: Dictionary = src.get("sky", {}).get(tod, {})
	p.merge(o, true)
	return p
