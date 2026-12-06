extends Node3D
const Flora = preload("res://art/field/flora.gd")
const CELL = 144.0
const RANGE = 1250.0
var habitat = FastNoiseLite.new()
var cells = {}
var position_cell = Vector2i(999999, 999999)
var atlas
var passage
var rocks: Mesh

func _ready():
	habitat.seed = 1691; habitat.frequency = 0.013; habitat.fractal_octaves = 3

func clear_of_town(port: int, p: Vector2) -> bool:
	var city: Dictionary = atlas.ports[port].city
	var local: Vector2 = atlas.local_at(port, p)
	for room in city.get("waterfront",{}).values():
		if (room.shape as Rect2).grow(2.).has_point(local):return false
	return not (local.x < 40.0 and local.x > -float(city.deep) -28.0 and absf(local.y) < float(city.front) * 0.57 + 22.0)

func add_to(groups: Dictionary, species: String, p: Vector2, y: float, origin: Vector2, rng: RandomNumberGenerator, scale_factor: float):
	if not groups.has(species): groups[species] = []
	var width = scale_factor * rng.randf_range(0.91, 1.11)
	var axes = Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(width, scale_factor, width))
	groups[species].append(Transform3D(axes, Vector3(p.x -origin.x, y, p.y -origin.y)))

func positions(key: Vector2i) -> Dictionary:
	var groups = {}
	var origin := Vector2(key) * CELL
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x, 1691, key.y))
	var port: int = atlas.nearest(origin + Vector2.ONE * CELL * 0.5)
	var profile = Flora.profile(port,atlas)
	var edge=Flora.Edge.for_port(port,atlas.ports[port].city)
	var cover:Color=atlas.terrain_source.ground_cover(origin) if port>=49 else Color.BLACK
	var dry = port == 7 or cover.r>.58
	if dry and port>=49:profile=Flora.DRY
	var delta = port == 16
	for i in int(17*(1.-cover.g)*lerpf(1.,.16,cover.r)):
		var centre = origin + Vector2(rng.randf(), rng.randf()) * CELL
		var density = habitat.get_noise_2dv(centre)
		if density < (-0.32 if not dry else 0.03): continue
		for j in rng.randi_range(2, 5):
			var p = centre + Vector2(rng.randfn(0, 8.0), rng.randfn(0, 6.0))
			if not clear_of_town(port,p) or passage.habitat(p).r>.16:continue
			if edge.paved(atlas.local_at(port,p),1.3):continue
			var h: float = atlas.height_at(p)
			if h > -0.33 and h < 2.8 and j == 0 and not delta and(port in [2, 3, 5, 7, 14, 15] or density > 0.23):
				add_to(groups, "Rock", p, h -0.13, origin, rng, rng.randf_range(0.17, 0.48))
			if h < 0.52: continue
			var east: float = atlas.height_at(p + Vector2(9, 0))
			var north: float = atlas.height_at(p + Vector2(0, 9))
			var slope = Vector2(east - h, north - h).length() / 9.0
			if slope > 0.84: continue
			var wet = h < 2.35 and slope < 0.15
			var shore = h < 5.4
			var species = profile[1 if wet else (0 if shore else (2 if density + 0.22 * rng.randf() > 0.12 else 3))]
			var scale_factor = rng.randf_range(0.64, 1.27)
			if delta and shore and not wet and density < 0.16: continue
			if dry: scale_factor *= 0.62
			var shrub_only = (slope > 0.53 or(shore and density < -0.05) or(dry and j % 2 == 0))
			if shrub_only: species = profile[4]; scale_factor *= 0.74
			var radius:float=Flora.footprint(species,scale_factor*1.11)
			if not edge.clear_of_frontages(atlas.local_at(port,p),radius):continue
			add_to(groups, species, p, h -0.045, origin, rng, scale_factor)
	return groups

func stream(at: Vector2, chart, channel):
	atlas = chart; passage = channel
	var cell := Vector2i((at / 48.0).floor())
	if cell == position_cell: return
	position_cell = cell
	var grid := Vector2i((at / CELL).floor())
	var wanted = {}
	for z in range(grid.y -9, grid.y + 10):
		for x in range(grid.x -9, grid.x + 10):
			var key = Vector2i(x, z)
			var corner = Vector2(key) * CELL
			var dist = at.distance_to(at.clamp(corner, corner + Vector2.ONE * CELL))
			if dist > RANGE: continue
			var world_key = Vector2i(((corner + Vector2.ONE * CELL * 0.5) / 384.0).floor())
			if not atlas.has_land(world_key) and not cells.has(key):
				if not atlas.has_land(Vector2i((corner / 384.0).floor())) and not atlas.has_land(Vector2i(((corner + Vector2.ONE * CELL) / 384.0).floor())): continue
			wanted[key] = true
			var tier = 0 if dist < 32 else (1 if dist < 155 else 2)
			var record: Array = cells.get(key, [])
			if record.is_empty():
				record = [-1, null, positions(key)]
				cells[key] = record
			if record[0] == tier: continue
			if is_instance_valid(record[1]): record[1].queue_free()
			record[0] = tier; record[1] = null
			if record[2].is_empty(): continue
			var parent = Node3D.new(); parent.position = Vector3(corner.x, 0, corner.y); add_child(parent); record[1] = parent
			for species in record[2]:
				var transforms: Array = record[2][species]
				if species == "Rock":
					if tier < 2:
						var pieces = MultiMesh.new()
						pieces.transform_format = MultiMesh.TRANSFORM_3D; pieces.mesh = rocks; pieces.instance_count = transforms.size()
						for n in transforms.size(): pieces.set_instance_transform(n, transforms[n])
						var stones = MultiMeshInstance3D.new(); stones.multimesh = pieces; parent.add_child(stones)
					continue
				if tier > 0:
					Flora.group(parent,species,transforms,Flora.PROFILE,0.,0.)
					continue
				var playable := []
				var backdrop := []
				var port: int = atlas.nearest(corner+Vector2.ONE*CELL*0.5)
				var edge = Flora.Edge.for_port(port,atlas.ports[port].city)
				for pose: Transform3D in transforms:
					var site: Vector2 = corner+Vector2(pose.origin.x,pose.origin.z)
					if edge.scenery(atlas.local_at(port,site)): backdrop.append(pose)
					else: playable.append(pose)
				Flora.profile_group(parent,species,backdrop,0.,0.)
				Flora.tree_cluster(parent,species,playable,0.)
	for key in cells.keys():
		if not wanted.has(key):
			if is_instance_valid(cells[key][1]): cells[key][1].queue_free()
			cells.erase(key)
