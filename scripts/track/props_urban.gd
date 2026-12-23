class_name PropsUrban
extends RefCounted
## Urban, industrial, race-circuit, airport, harbour and police props (W3).
## make(name, variant, far) -> Geo: origin on the ground, +Z faces the road.
## Material: NAMES[name].mat when present ("facade" / "sign"), else "prop" (vcolor).

const Geo := preload("res://scripts/track/geo.gd")
const K := preload("res://scripts/track/props_urban_kit.gd")
const Towers := preload("res://scripts/track/props_urban_sky.gd")
const City := preload("res://scripts/track/props_urban_city.gd")
const Industry := preload("res://scripts/track/props_urban_industry.gd")
const Circuit := preload("res://scripts/track/props_urban_track.gd")
const Distant := preload("res://scripts/track/props_urban_far.gd")

const VARIANTS := 3

const NAMES := {
	"skyscraper_a": {"r": 21.2, "h": 162.5, "far": true, "mat": "facade"},
	"skyscraper_b": {"r": 17.0, "h": 158.8, "far": true, "mat": "facade"},
	"skyscraper_c": {"r": 21.7, "h": 125.3, "far": true, "mat": "facade"},
	"skyscraper_d": {"r": 19.8, "h": 142.5, "far": true, "mat": "facade"},
	"skyscraper_e": {"r": 20.5, "h": 169.8, "far": true, "mat": "facade"},
	"skyscraper_f": {"r": 21.4, "h": 156.7, "far": true, "mat": "facade"},
	"skyscraper_g": {"r": 19.4, "h": 135.6, "far": true, "mat": "facade"},
	"skyscraper_h": {"r": 21.3, "h": 138.4, "far": true, "mat": "facade"},
	"sky_twin": {"r": 30.1, "h": 146.8, "far": true, "mat": "facade"},
	"sky_sail": {"r": 28.6, "h": 141.8, "far": true, "mat": "facade"},
	"sky_needle": {"r": 13.8, "h": 211.1, "far": true, "mat": "facade"},
	"neon_block_a": {"r": 10.1, "h": 21.0, "far": true},
	"neon_block_b": {"r": 7.8, "h": 33.4, "far": true},
	"neon_block_c": {"r": 13.9, "h": 17.4, "far": true},
	"neon_block_d": {"r": 10.4, "h": 22.7, "far": true},
	"neon_block_e": {"r": 10.4, "h": 28.6, "far": true},
	"neon_sign_v": {"r": 0.9, "h": 10.8, "far": true},
	"vending_box": {"r": 0.7, "h": 2.0, "far": false},
	"overhead_wires": {"r": 14.5, "h": 9.0, "far": true},
	"container_stack": {"r": 6.8, "h": 7.9, "far": true},
	"container_single": {"r": 3.3, "h": 2.6, "far": true},
	"gantry_crane": {"r": 13.6, "h": 19.2, "far": true},
	"harbor_crane": {"r": 33.5, "h": 50.1, "far": true},
	"ship_cargo": {"r": 39.6, "h": 22.6, "far": true},
	"warehouse": {"r": 14.4, "h": 10.2, "far": true},
	"silo": {"r": 9.9, "h": 24.5, "far": true},
	"tank_farm": {"r": 16.5, "h": 12.1, "far": true},
	"chimney_stack": {"r": 7.2, "h": 44.6, "far": true},
	"pipes": {"r": 9.6, "h": 6.3, "far": true},
	"hangar": {"r": 18.9, "h": 11.1, "far": true},
	"control_tower": {"r": 7.8, "h": 36.5, "far": true},
	"airliner": {"r": 20.1, "h": 12.1, "far": true},
	"jet_small": {"r": 8.5, "h": 5.6, "far": true},
	"runway_light": {"r": 0.2, "h": 0.7, "far": false},
	"radar": {"r": 4.8, "h": 16.1, "far": true},
	"grandstand": {"r": 14.8, "h": 12.8, "far": true},
	"pit_building": {"r": 17.3, "h": 15.2, "far": true},
	"tyre_wall": {"r": 2.0, "h": 0.9, "far": false},
	"catch_fence": {"r": 3.1, "h": 4.1, "far": true},
	"marshal_post": {"r": 2.1, "h": 3.2, "far": true},
	"podium": {"r": 4.5, "h": 5.3, "far": true},
	"flood_light": {"r": 2.2, "h": 30.3, "far": true},
	"gas_station": {"r": 10.8, "h": 7.2, "far": true},
	"roadworks": {"r": 4.1, "h": 2.9, "far": true},
	"billboard_a": {"r": 6.2, "h": 8.0, "far": true, "mat": "sign"},
	"billboard_b": {"r": 8.2, "h": 12.6, "far": true, "mat": "sign"},
	"billboard_c": {"r": 3.8, "h": 4.5, "far": true, "mat": "sign"},
	"yacht": {"r": 9.9, "h": 6.8, "far": true},
	"pier": {"r": 12.2, "h": 3.4, "far": true},
	"lighthouse": {"r": 8.6, "h": 27.8, "far": true},
	"mosque_small_day": {"r": 9.4, "h": 24.4, "far": true},
	"apartment_day_a": {"r": 10.4, "h": 22.6, "far": true, "mat": "facade"},
	"apartment_day_b": {"r": 12.3, "h": 19.4, "far": true, "mat": "facade"},
	"apartment_day_c": {"r": 8.9, "h": 28.4, "far": true, "mat": "facade"},
	"apartment_day_d": {"r": 11.2, "h": 25.2, "far": true, "mat": "facade"},
	"market_stall": {"r": 2.3, "h": 3.0, "far": true},
	"ferris_wheel": {"r": 23.2, "h": 48.2, "far": true},
	"stadium": {"r": 39.7, "h": 31.3, "far": true},
	"water_tower": {"r": 5.3, "h": 26.5, "far": true},
	"telecom_mast": {"r": 4.7, "h": 49.5, "far": true},
	"wind_turbine": {"r": 19.2, "h": 64.5, "far": true},
	"toll_gate": {"r": 4.6, "h": 5.1, "far": true},
	"parked_car_a": {"r": 2.2, "h": 1.6, "far": true},
	"parked_car_b": {"r": 2.5, "h": 1.5, "far": true},
	"parked_car_c": {"r": 2.4, "h": 2.0, "far": true},
	"bus_stop": {"r": 3.6, "h": 3.8, "far": true},
	"police_barrier": {"r": 2.3, "h": 1.7, "far": true},
	"spike_strip": {"r": 2.6, "h": 0.6, "far": false},
	"speed_camera": {"r": 0.8, "h": 5.0, "far": true},
}

static func make(name: String, variant: int, far: bool) -> Geo:
	var g := Geo.new()
	var v := posmod(variant, VARIANTS)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name) + v * 7919
	var last := name.right(1)
	if far and Distant.make(g, name, v):
		return g
	match name:
		"skyscraper_a", "skyscraper_b", "skyscraper_c", "skyscraper_d", "skyscraper_e", "skyscraper_f", "skyscraper_g", "skyscraper_h":
			Towers.skyscraper(g, last, v, far)
		"sky_twin": Towers.twin(g, v, far)
		"sky_sail": Towers.sail(g, v, far)
		"sky_needle": Towers.needle(g, v, far)
		"apartment_day_a", "apartment_day_b", "apartment_day_c", "apartment_day_d":
			Towers.apartment(g, last, v, far)
		"neon_block_a", "neon_block_b", "neon_block_c", "neon_block_d", "neon_block_e":
			City.neon_block(g, last, v, rng, far)
		"neon_sign_v": City.neon_sign_v(g, v, far)
		"vending_box": City.vending_box(g, v, far)
		"overhead_wires": City.overhead_wires(g, v, far)
		"market_stall": City.market_stall(g, v, rng, far)
		"bus_stop": City.bus_stop(g, v, far)
		"mosque_small_day": City.mosque(g, v)
		"water_tower": City.water_tower(g, v)
		"telecom_mast": City.telecom_mast(g, v)
		"wind_turbine": City.wind_turbine(g, v)
		"toll_gate": City.toll_gate(g, v)
		"parked_car_a", "parked_car_b", "parked_car_c": City.parked_car(g, last, v, far)
		"ferris_wheel": City.ferris_wheel(g, v)
		"stadium": City.stadium(g, v)
		"lighthouse": City.lighthouse(g, v)
		"pier": City.pier(g, v, rng)
		"yacht": City.yacht(g, v)
		"gas_station": City.gas_station(g, v)
		"billboard_a", "billboard_b", "billboard_c": City.billboard(g, last, v, far)
		"container_single": Industry.container_single(g, v, far)
		"container_stack": Industry.container_stack(g, v, rng)
		"gantry_crane": Industry.gantry_crane(g, v)
		"harbor_crane": Industry.harbor_crane(g, v)
		"ship_cargo": Industry.ship_cargo(g, v, rng)
		"warehouse": Industry.warehouse(g, v, far)
		"silo": Industry.silo(g, v)
		"tank_farm": Industry.tank_farm(g, v)
		"chimney_stack": Industry.chimney_stack(g, v)
		"pipes": Industry.pipes(g, v)
		"hangar": Industry.hangar(g, v)
		"control_tower": Industry.control_tower(g, v)
		"airliner": Industry.airliner(g, v)
		"jet_small": Industry.jet_small(g, v)
		"runway_light": Industry.runway_light(g, v, far)
		"radar": Industry.radar(g, v)
		"grandstand": Circuit.grandstand(g, v, rng)
		"pit_building": Circuit.pit_building(g, v)
		"tyre_wall": Circuit.tyre_wall(g, v, far)
		"catch_fence": Circuit.catch_fence(g, v, far)
		"marshal_post": Circuit.marshal_post(g, v)
		"podium": Circuit.podium(g, v)
		"flood_light": Circuit.flood_light(g, v, far)
		"roadworks": Circuit.roadworks(g, v)
		"police_barrier": Circuit.police_barrier(g, v)
		"spike_strip": Circuit.spike_strip(g, v)
		"speed_camera": Circuit.speed_camera(g, v)
		_:
			push_warning("PropsUrban: unknown prop " + name)
	var mat: String = NAMES.get(name, {}).get("mat", "prop")
	if mat == "prop":
		K.ground_shade(g)
	return g
