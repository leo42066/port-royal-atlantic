extends Node3D

const Flora = preload("res://art/field/flora.gd")
const STATURE=[0.68,0.9,1.08,0.29,0.5,0.88,0.77,1.17,0.9,1.03]
const SPAN := 32.0
const ORIGIN := Vector2(-4470, -4410)
const FIELD := Rect2(ORIGIN, Vector2(3072, 3072))
const TOWN_ORIGIN := Vector2(-340, -550)
const TOWN_BOUNDS := Rect2(TOWN_ORIGIN, Vector2(420, 720))
const STANDS := "res://data/passage_plants.json"
const COAST_TEXTURE = preload("res://art/passage/estuary.png")
const TOWN_TEXTURE = preload("res://art/passage/town_floor.png")
var field: Image
var town: Image
var layout: Dictionary
var patch_nodes: Dictionary = {}
var grass_nodes: Dictionary = {}
var cell := Vector2i(999999, 999999)
var grass_cell := Vector2i(999999, 999999)
var meshes: Dictionary = {}
var grass_meshes: Array[Mesh] = []
var card: QuadMesh
var dims: Array
var atlas

func habitat(p: Vector2) -> Color:
	if not FIELD.has_point(p): return Color(0, 0, 0, 0)
	if field == null:
		field = COAST_TEXTURE.get_image()
		if field.is_compressed(): field.decompress()
	return field.get_pixelv(Vector2i((p - ORIGIN) / 3.0))

func ready_assets():
	if not layout.is_empty(): return
	layout = JSON.parse_string(FileAccess.get_file_as_string(STANDS))
	dims = layout.profiles
	var subdivisions = {}
	for rows in layout.tiles.values():
		for row in rows:
			var xy = Vector2i((Vector2(row[0], row[1]) / SPAN).floor())
			var label = "%d,%d" % [xy.x, xy.y]
			if not subdivisions.has(label): subdivisions[label] = []
			subdivisions[label].append(row)
	layout.tiles = subdivisions; layout.cache = {}
	for label in subdivisions:
		var xy = label.split(",")
		layout.cache[label] = Rect2(Vector2(float(xy[0]), float(xy[1])) * SPAN, Vector2.ONE * SPAN)
	town = TOWN_TEXTURE.get_image()
	if town.is_compressed(): town.decompress()
	card = QuadMesh.new()
	var distant := ShaderMaterial.new()
	distant.shader = preload("res://art/passage/profile.gdshader")
	distant.set_shader_parameter("silhouettes", load("res://art/passage/profiles.png"))
	card.material = distant
	for species in ["sea-oats", "beach-morning-glory", "sea-oats"]:
		grass_meshes.append(preload("res://art/field/flora.gd").mesh(species, 1))

func mesh_for(kind: int, tier: int) -> Mesh:
	return preload("res://art/field/flora.gd").mesh(preload("res://art/field/flora.gd").CHANNEL[kind], tier)

func batch(parent: Node3D, mesh: Mesh, transforms: Array, indices: Array = [], shadow := true):
	if transforms.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = not indices.is_empty()
	mm.mesh = mesh; mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if mm.use_custom_data: mm.set_instance_custom_data(i, Color(float(indices[i]) / 15.0, 0, 0, 1))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	if not shadow: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

func make_stand(tile: Vector2i, rows: Array, tier: int) -> Node3D:
	var corner := Vector2(tile) * SPAN
	var stand := Node3D.new(); stand.position = Vector3(corner.x, 0, corner.y)
	var groups := {}
	var scenery := {}
	var edge = Flora.Edge.for_port(1,atlas.ports[1].city)
	for row in rows:
		var pt := Vector2(row[0], row[1]); var kind := int(row[2]); var size := float(row[3])
		if not edge.clear_of_frontages(atlas.local_at(1,pt),Flora.footprint(Flora.CHANNEL[kind],size*float(STATURE[kind]))):continue
		var height: float = atlas.height_at(pt) - (0.05 if kind < 5 else 0.085)
		var loc := Vector3(pt.x -corner.x, height, pt.y -corner.y)
		var group := scenery if tier != 0 or edge.scenery(atlas.local_at(1,pt)) else groups
		if not group.has(kind): group[kind] = []
		var stature: float = STATURE[kind]
		group[kind].append(Transform3D(Basis(Vector3.UP, row[4]).scaled_local(Vector3.ONE * size * stature), loc))
	for kind in groups:
		Flora.tree_cluster(stand,Flora.CHANNEL[kind],groups[kind],0.)
	for kind in scenery:
		if tier == 0: Flora.profile_group(stand,Flora.CHANNEL[kind],scenery[kind],0.,0.)
		else: Flora.group(stand,Flora.CHANNEL[kind],scenery[kind],Flora.PROFILE,0.,0.)
	add_child(stand)
	return stand

func stream(at: Vector2, chart):
	atlas = chart
	var next := Vector2i((at / 12.0).floor())
	if next != cell:
		cell = next
		if FIELD.grow(1150.0).has_point(at): ready_assets()
		if not layout.is_empty():
			for key in layout.tiles:
				var bounds: Rect2 = layout.cache[key]
				var nearest := at.clamp(bounds.position, bounds.end)
				var range_m := at.distance_to(nearest)
				var old: int = patch_nodes[key][0] if patch_nodes.has(key) else 3
				var tier := 0 if range_m < (44. if old == 0 else 38.) else (2 if range_m < 1190. else 3)
				if tier == old: continue
				if old != 3:
					patch_nodes[key][1].queue_free(); patch_nodes.erase(key)
				if tier < 3:
					var tile := Vector2i(bounds.position / SPAN)
					patch_nodes[key] = [tier, make_stand(tile, layout.tiles[key], tier)]
	var new_grass_cell := Vector2i((at / 16.0).floor())
	if new_grass_cell == grass_cell: return
	grass_cell = new_grass_cell
	for k in grass_nodes.keys():
		if(k - grass_cell).abs().x > 3 or(k - grass_cell).abs().y > 3:
			if is_instance_valid(grass_nodes[k]): grass_nodes[k].queue_free()
			grass_nodes.erase(k)
	if layout.is_empty() or not FIELD.has_point(at): return
	for zi in range(-3, 4):
		for xi in range(-3, 4):
			var k = grass_cell + Vector2i(xi, zi)
			if not grass_nodes.has(k): grass_nodes[k] = grass_patch(k)

func grass_patch(k: Vector2i) -> Node3D:
	var corner := Vector2(k) * 16.0; var groups = [[], [], []]; var backdrop = [[], [], []]
	var edge = Flora.Edge.for_port(1,atlas.ports[1].city)
	var rng := RandomNumberGenerator.new(); rng.seed = hash(k) + 7691
	for i in 14:
		var center := corner + Vector2(rng.randf(), rng.randf()) * 16
		var zone := habitat(center)
		if zone.r < 0.16: continue
		var local: Vector2 = atlas.local_at(1, center)
		var urban := TOWN_BOUNDS.has_point(local)
		var garden = town.get_pixelv(Vector2i((local - TOWN_ORIGIN) * 2.0)) if urban else Color.BLACK
		var h: float = atlas.height_at(center)
		var coverage := smoothstep(0.43, 0.8, zone.b) * smoothstep(0.68, 2.4, h)
		if urban and garden.b > 0.09: coverage = smoothstep(0.035, 0.73, garden.g) * smoothstep(0.025, 0.19, garden.r) * smoothstep(0.45, 1.0, h)
		if rng.randf() > coverage * 0.93: continue
		for j in rng.randi_range(2, 4):
			var pt := center + Vector2(rng.randfn(0, 0.58), rng.randfn(0, 0.58))
			var lp: Vector2 = atlas.local_at(1, pt)
			if TOWN_BOUNDS.has_point(lp) and town.get_pixelv(Vector2i((lp - TOWN_ORIGIN) * 2.0)).r < 0.067: continue
			var at_y: float = atlas.height_at(pt)
			if at_y < 0.5: continue
			var size := rng.randf_range(0.2, 0.58) * lerpf(0.55, 1.0, coverage)
			if not edge.clear_of_frontages(lp,Flora.footprint("sea-oats",size*1.32)):continue
			var plants: Array = backdrop if edge.scenery(lp) else groups
			plants[posmod(j,3)].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(1.32, 1.08, 1.32) * size), Vector3(pt.x -corner.x, at_y + 0.01, pt.y -corner.y)))
	if groups[0].is_empty() and backdrop[0].is_empty(): return null
	var ground := Node3D.new(); ground.position = Vector3(corner.x, 0, corner.y); add_child(ground)
	for i in 3:
		var species: String = ["sea-oats","beach-morning-glory","sea-oats"][i]
		Flora.group(ground,species,groups[i],1,0.,13.)
		Flora.group(ground,species,groups[i],Flora.PROFILE,13.,54.)
		Flora.group(ground,species,backdrop[i],Flora.PROFILE,0.,54.)
	return ground
