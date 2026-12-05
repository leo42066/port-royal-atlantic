extends Node3D
const Flora = preload("res://art/field/flora.gd")
const CELL = 16.0
var cells = {}
var previous = Vector2i(999999, 999999)
var habitat = FastNoiseLite.new()

func _ready():
	habitat.seed = 197; habitat.frequency = 0.061

func stream(at: Vector2, atlas, passage):
	var centre := Vector2i((at / CELL).floor())
	if centre == previous: return
	previous = centre
	for k in cells.keys():
		if(k - centre).abs().x > 3 or(k - centre).abs().y > 3:
			if is_instance_valid(cells[k]): cells[k].queue_free()
			cells.erase(k)
	for z in range(-3, 4):
		for x in range(-3, 4):
			var key = centre + Vector2i(x, z)
			if not cells.has(key): cells[key] = make_cell(key, atlas, passage)

func make_cell(cell: Vector2i, atlas, passage):
	var origin = Vector2(cell) * CELL
	var port: int = atlas.nearest(origin)
	var city: Dictionary = atlas.ports[port].city
	var local: Vector2 = atlas.local_at(port, origin)
	if local.x < 30 and local.x > -float(city.deep) -12 and abs(local.y) < float(city.front) * 0.55 + 10: return null
	var profile = Flora.profile(port,atlas)
	var rng = RandomNumberGenerator.new(); rng.seed = hash(Vector3i(cell.x, 717, cell.y))
	var groups = {}; var backdrop = {}
	var edge = Flora.Edge.for_port(port,city)
	for i in 12:
		var centre = origin + Vector2(rng.randf(), rng.randf()) * CELL
		if habitat.get_noise_2dv(centre) < -0.12: continue
		var h: float = atlas.height_at(centre)
		if h < 0.57 or h > 210 or passage.habitat(centre).r > 0.16: continue
		if absf(atlas.height_at(centre + Vector2(2.0, 1.0)) - h) > 1.0: continue
		var species: String = profile[5 if h < 2.4 else 6]
		if port <= 9 and h > 6.2: species = "beach-morning-glory" if h < 15.0 else ""
		if species.is_empty(): continue
		for j in rng.randi_range(2, 5):
			var pt = centre + Vector2(rng.randfn(0, 0.61), rng.randfn(0, 0.61))
			var y: float = atlas.height_at(pt)
			if y < 0.52:continue
			var sc = rng.randf_range(0.3, 0.75)
			if not edge.clear_of_frontages(atlas.local_at(port,pt),Flora.footprint(species,sc)):continue
			var plants: Dictionary = backdrop if edge.scenery(atlas.local_at(port,pt)) else groups
			if not plants.has(species): plants[species] = []
			plants[species].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3.ONE * sc), Vector3(pt.x -origin.x, y -0.012, pt.y -origin.y)))
	if groups.is_empty() and backdrop.is_empty(): return null
	var node = Node3D.new(); node.position = Vector3(origin.x, 0, origin.y); add_child(node)
	for species in groups:
		Flora.group(node,species,groups[species],1,0.,13.)
		Flora.group(node,species,groups[species],Flora.PROFILE,13.,55.)
	for species in backdrop: Flora.group(node,species,backdrop[species],Flora.PROFILE,0.,55.)
	return node
