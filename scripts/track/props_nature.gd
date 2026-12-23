class_name PropsNature
extends RefCounted
## Nature and landmark props (W2). make() returns a Geo builder: origin on the ground, +Z towards the road.
##
## NAMES[name]: r = footprint radius (m), h = height (m), far = worth drawing at distance,
## mat = "prop" (shaders/vcolor) or "foliage" (shaders/foliage, leaf atlas).
## "balloon" floats: its basket hangs 17-36 m above the origin (depends on the variant).

const Geo := preload("res://scripts/track/geo.gd")
const Rocks := preload("res://scripts/track/props_nature_rocks.gd")
const Plants := preload("res://scripts/track/props_nature_plants.gd")
const Built := preload("res://scripts/track/props_nature_built.gd")
const Farm := preload("res://scripts/track/props_nature_farm.gd")
const VARIANTS := 3

const NAMES := {
	"fairy_chimney": {"r": 3.0, "h": 10.0, "far": true, "mat": "prop"},
	"fairy_cluster": {"r": 9.0, "h": 15.0, "far": true, "mat": "prop"},
	"rock_red": {"r": 2.6, "h": 4.2, "far": true, "mat": "prop"},
	"rock_grey": {"r": 2.6, "h": 2.4, "far": true, "mat": "prop"},
	"boulder": {"r": 2.3, "h": 2.3, "far": true, "mat": "prop"},
	"arch_rock": {"r": 11.0, "h": 10.5, "far": true, "mat": "prop"},
	"mesa_wall": {"r": 16.0, "h": 20.0, "far": true, "mat": "prop"},
	"dune": {"r": 13.0, "h": 5.0, "far": true, "mat": "prop"},
	"cactus": {"r": 1.4, "h": 5.4, "far": true, "mat": "prop"},
	"dead_tree": {"r": 2.8, "h": 5.4, "far": true, "mat": "prop"},
	"snow_pine": {"r": 2.6, "h": 9.8, "far": true, "mat": "prop"},
	"snow_bank": {"r": 4.0, "h": 1.4, "far": true, "mat": "prop"},
	"ice_block": {"r": 2.1, "h": 4.4, "far": true, "mat": "prop"},
	"iceberg": {"r": 11.0, "h": 15.0, "far": true, "mat": "prop"},
	"hut_snow": {"r": 4.2, "h": 4.8, "far": true, "mat": "prop"},
	"lava_rock": {"r": 2.4, "h": 2.3, "far": true, "mat": "prop"},
	"basalt_column": {"r": 3.4, "h": 7.5, "far": true, "mat": "prop"},
	"volcano": {"r": 60.0, "h": 72.0, "far": true, "mat": "prop"},
	"maple_red": {"r": 3.0, "h": 7.5, "far": true, "mat": "prop"},
	"maple_orange": {"r": 3.0, "h": 7.5, "far": true, "mat": "prop"},
	"bamboo": {"r": 2.0, "h": 8.6, "far": true, "mat": "prop"},
	"torii_like_gate": {"r": 3.8, "h": 5.4, "far": true, "mat": "prop"},
	"stone_lantern": {"r": 0.75, "h": 2.5, "far": false, "mat": "prop"},
	"jungle_tree": {"r": 5.2, "h": 14.5, "far": true, "mat": "foliage"},
	"fern_clump": {"r": 2.3, "h": 1.2, "far": false, "mat": "prop"},
	"banana_plant": {"r": 2.5, "h": 4.2, "far": true, "mat": "prop"},
	"bamboo_hut": {"r": 3.7, "h": 5.8, "far": true, "mat": "prop"},
	"sunflower_field": {"r": 6.0, "h": 2.0, "far": true, "mat": "prop"},
	"hay_bale": {"r": 2.2, "h": 2.8, "far": true, "mat": "prop"},
	"windmill_old": {"r": 6.0, "h": 13.0, "far": true, "mat": "prop"},
	"farm_fence": {"r": 3.1, "h": 1.3, "far": true, "mat": "prop"},
	"tractor": {"r": 2.3, "h": 2.85, "far": true, "mat": "prop"},
	"barn": {"r": 5.4, "h": 6.0, "far": true, "mat": "prop"},
	"beehive": {"r": 2.3, "h": 1.4, "far": false, "mat": "prop"},
	"tea_terrace": {"r": 8.5, "h": 5.6, "far": true, "mat": "prop"},
	"wooden_house_yayla": {"r": 4.8, "h": 6.8, "far": true, "mat": "prop"},
	"stone_bridge_small": {"r": 7.5, "h": 5.0, "far": true, "mat": "prop"},
	"ruin_column": {"r": 4.4, "h": 7.5, "far": true, "mat": "prop"},
	"ruin_wall": {"r": 4.6, "h": 3.9, "far": true, "mat": "prop"},
	"ruin_theatre": {"r": 12.8, "h": 5.2, "far": true, "mat": "prop"},
	"olive_tree": {"r": 2.6, "h": 5.2, "far": true, "mat": "prop"},
	"cypress_far": {"r": 3.6, "h": 9.9, "far": true, "mat": "foliage"},
	"balloon": {"r": 6.0, "h": 52.0, "far": true, "mat": "prop"},
	"waterfall": {"r": 11.0, "h": 16.0, "far": true, "mat": "prop"},
	"cliff_grey": {"r": 13.0, "h": 21.0, "far": true, "mat": "prop"},
	"flock_sheep": {"r": 3.2, "h": 1.3, "far": true, "mat": "prop"},
}

static func make(name: String, variant: int, far: bool) -> Geo:
	var g := Geo.new()
	var v := posmod(variant, VARIANTS)
	match name:
		"rock_red", "rock_grey", "boulder": Rocks.rocks(g, name, v, far)
		"fairy_chimney": Rocks.fairy(g, false, v, far)
		"fairy_cluster": Rocks.fairy(g, true, v, far)
		"arch_rock": Rocks.arch_rock(g, v, far)
		"mesa_wall": Rocks.mesa_wall(g, v, far)
		"cliff_grey": Rocks.cliff_grey(g, v, far)
		"dune": Rocks.dune(g, v, far)
		"lava_rock": Rocks.lava_rock(g, v, far)
		"basalt_column": Rocks.basalt_column(g, v, far)
		"volcano": Rocks.volcano(g, v, far)
		"ice_block": Rocks.ice_block(g, v, far)
		"iceberg": Rocks.iceberg(g, v, far)
		"snow_bank": Rocks.snow_bank(g, v, far)
		"cactus": Plants.cactus(g, v, far)
		"dead_tree": Plants.dead_tree(g, v, far)
		"snow_pine": Plants.snow_pine(g, v, far)
		"maple_red": Plants.maple(g, false, v, far)
		"maple_orange": Plants.maple(g, true, v, far)
		"olive_tree": Plants.olive(g, v, far)
		"bamboo": Plants.bamboo(g, v, far)
		"jungle_tree": Plants.jungle_tree(g, v, far)
		"cypress_far": Plants.cypress_far(g, v, far)
		"fern_clump": Plants.fern_clump(g, v, far)
		"banana_plant": Plants.banana_plant(g, v, far)
		"torii_like_gate": Built.gate(g, v, far)
		"stone_lantern": Built.lantern(g, v, far)
		"hut_snow": Built.hut_snow(g, v, far)
		"bamboo_hut": Built.bamboo_hut(g, v, far)
		"wooden_house_yayla": Built.yayla_house(g, v, far)
		"barn": Built.barn(g, v, far)
		"windmill_old": Built.windmill(g, v, far)
		"stone_bridge_small": Built.stone_bridge(g, v, far)
		"ruin_column": Built.ruin_column(g, v, far)
		"ruin_wall": Built.ruin_wall(g, v, far)
		"ruin_theatre": Built.ruin_theatre(g, v, far)
		"farm_fence": Farm.fence(g, v, far)
		"hay_bale": Farm.hay_bale(g, v, far)
		"sunflower_field": Farm.sunflowers(g, v, far)
		"tractor": Farm.tractor(g, v, far)
		"beehive": Farm.beehive(g, v, far)
		"tea_terrace": Farm.tea_terrace(g, v, far)
		"flock_sheep": Farm.flock(g, v, far)
		"balloon": Farm.balloon(g, v, far)
		"waterfall": Farm.waterfall(g, v, far)
		_: push_warning("PropsNature: unknown prop " + name)
	return g
