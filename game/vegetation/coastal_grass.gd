extends Node3D

const GrassPatch = preload("res://addons/simplegrasstextured/grass.gd")
const CELL:= 24.0
const RADIUS:= 3
var passage
var meadow:= FastNoiseLite.new()
const GRASS_MESHES = [preload("res://vegetation/bermuda_0.res"), preload("res://vegetation/bermuda_1.res"), preload("res://vegetation/bermuda_2.res")]
var center:= Vector2i(999999, 999999)
var patches: Dictionary = {}

func _ready():
	meadow.seed = 1691; meadow.frequency = 0.052; meadow.fractal_octaves = 3

func stream(point: Vector2, atlas):
	var cell:= Vector2i((point / CELL).floor())
	if cell == center: return
	center = cell
	for key: Vector2i in patches.keys():
		var distance: Vector2i = (key - cell).abs()
		if maxi(distance.x, distance.y) > RADIUS:
			if patches[key]: patches[key].queue_free()
			patches.erase(key)
	for y in range(- RADIUS, RADIUS + 1):
		for x in range(- RADIUS, RADIUS + 1):
			var key:= cell + Vector2i(x, y)
			if not patches.has(key): patches[key] = create_patch(key, atlas)

func create_patch(cell: Vector2i, atlas):
	var origin:= Vector2(cell) * CELL
	var town: int = atlas.nearest(origin)
	var city: Dictionary = atlas.ports[town].city
	var local: Vector2 = atlas.local_at(town, origin)
	if local.x > - float(city.deep) - 9 and local.x < 32 and absf(local.y) < float(city.front) * 0.54 + 12: return null
	var rng:= RandomNumberGenerator.new()
	rng.seed = hash(cell)
	var tufts: Array[Transform3D] = []
	for cluster in 57:
		var patch:= origin + Vector2(rng.randf(), rng.randf()) * CELL
		if passage != null and passage.habitat(patch).r > 0.16: continue
		var ground: float = atlas.height_at(patch)
		if ground < 1.6 or ground > 135.0: continue
		var slope:= Vector2(atlas.height_at(patch + Vector2(2, 0)) - ground, atlas.height_at(patch + Vector2(0, 2)) - ground) * 0.5
		if slope.length() > 0.6: continue
		var coverage:= smoothstep(- 0.38, 0.31, meadow.get_noise_2dv(patch))
		for blade in roundi(lerpf(2, 15, coverage)):
			var at:= patch + Vector2(rng.randfn(0, 1.9), rng.randfn(0, 1.9))
			var h: float = atlas.height_at(at)
			if h < 1.5: continue
			var size_factor:= rng.randf_range(0.63, 1.35) * lerpf(0.62, 1.16, coverage)
			tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(1.18, 1.45, 1.18) * size_factor), Vector3(at.x - origin.x, h - 0.025, at.y - origin.y)))
	if tufts.is_empty(): return null
	var grass:= GrassPatch.new()
	grass.name = "DuneGrass"; grass.position = Vector3(origin.x, 0, origin.y)
	grass.mesh = GRASS_MESHES[posmod(hash(cell), 3)]
	grass.texture_albedo = preload("res://vegetation/bermuda.png")
	grass.alpha_scissor_threshold = 0.37; grass.light_mode = 1
	grass.interactive = false; grass.albedo = Color("#a3ba86")
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grass.visibility_range_end = 78.0; add_child(grass)
	grass.multimesh.instance_count = tufts.size()
	for idx in tufts.size(): grass.multimesh.set_instance_transform(idx, tufts[idx])
	return grass
