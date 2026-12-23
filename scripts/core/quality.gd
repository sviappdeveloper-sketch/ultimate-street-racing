extends Node
## Autoload "Quality": graphics presets (0 low, 1 medium, 2 high).
## Owns viewport 3D scale, MSAA, shadows, glow and particle density.

signal changed

var level := 1

## Adaptive resolution: trades sharpness for frame rate while racing.
var adaptive := false
var _scale := 1.0
var _acc := 0.0
var _frames := 0

func _ready() -> void:
	var g := get_node_or_null("/root/Game")
	if g:
		g.settings_changed.connect(_on_settings)
		apply(int(g.settings.get("quality", 1)))
	else:
		apply(level)

func _on_settings() -> void:
	var q := int(get_node("/root/Game").settings.get("quality", 1))
	if q != level:
		apply(q)

func apply(l: int) -> void:
	level = clampi(l, 0, 2)
	var vp := get_tree().root
	_scale = pick(0.65, 0.8, 1.0)
	vp.scaling_3d_scale = _scale
	vp.msaa_3d = pick(Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X)
	RenderingServer.directional_shadow_atlas_set_size(pick(1024, 1536, 2048), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(pick(
		RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW))
	changed.emit()

func _process(dt: float) -> void:
	if not adaptive or dt > 0.25:  # ignore loading hitches
		return
	_acc += dt
	_frames += 1
	if _acc < 1.5:
		return
	var fps := _frames / _acc
	_acc = 0.0
	_frames = 0
	var top: float = pick(0.65, 0.8, 1.0)
	var target := _scale
	if fps < 50.0:
		target = maxf(0.5, _scale - (0.12 if fps < 38.0 else 0.06))
	elif fps > 57.5:
		target = minf(top, _scale + 0.02)
	if absf(target - _scale) > 0.001:
		_scale = target
		get_tree().root.scaling_3d_scale = _scale

func pick(lo: Variant, md: Variant, hi: Variant) -> Variant:
	return [lo, md, hi][level]

func particle_density() -> float:
	return pick(0.4, 0.7, 1.0)

## Glow settings for a scene's environment.
func configure_environment(env: Environment) -> void:
	env.glow_enabled = level > 0
	env.glow_intensity = pick(0.0, 0.55, 0.75)
	env.glow_bloom = pick(0.0, 0.02, 0.05)

## Shadow settings for a scene's key light.
func configure_sun(sun: DirectionalLight3D) -> void:
	sun.shadow_enabled = level > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if level < 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = pick(40.0, 70.0, 150.0)
