extends RefCounted


const ISLAND = ["sea-grape", "red-mangrove", "west-indian-mahogany", "kapok", "sea-grape", "beach-morning-glory", "sea-oats", "coconut-palm"]
const CUBAN = ["sea-grape", "red-mangrove", "west-indian-mahogany", "royal-palm", "saw-palmetto", "beach-morning-glory", "sea-oats", "royal-palm"]
const CAY = ["sea-grape", "red-mangrove", "west-indian-mahogany", "cabbage-palm", "saw-palmetto", "beach-morning-glory", "sea-oats", "coconut-palm"]
const DRY = ["sea-grape", "red-mangrove", "sea-grape", "sea-grape", "spanish-dagger", "beach-morning-glory", "spanish-dagger", "sea-grape"]
const GULF = ["sea-grape", "red-mangrove", "west-indian-mahogany", "kapok", "sea-grape", "beach-morning-glory", "sea-oats", "coconut-palm"]
const FLORIDA = ["southern-live-oak", "cabbage-palm", "southern-live-oak", "sweetbay-magnolia", "saw-palmetto", "smooth-cordgrass", "sea-oats", "cabbage-palm"]
const CAROLINA = ["wax-myrtle", "southern-live-oak", "southern-live-oak", "sweetbay-magnolia", "wax-myrtle", "smooth-cordgrass", "sea-oats", "southern-live-oak"]
const JAMES = ["wax-myrtle", "red-maple", "swamp-white-oak", "southern-live-oak", "wax-myrtle", "soft-rush", "little-bluestem", "red-maple"]
const DELAWARE = ["red-maple", "swamp-white-oak", "swamp-white-oak", "red-maple", "highbush-blueberry", "soft-rush", "little-bluestem", "red-maple"]
const HUDSON = ["red-maple", "swamp-white-oak", "sugar-maple", "swamp-white-oak", "highbush-blueberry", "smooth-cordgrass", "american-beachgrass", "sugar-maple"]
const BOSTON = ["red-maple", "swamp-white-oak", "eastern-white-pine", "sugar-maple", "highbush-blueberry", "smooth-cordgrass", "american-beachgrass", "sugar-maple"]
const DELTA = ["wax-myrtle", "red-maple", "southern-live-oak", "sweetbay-magnolia", "wax-myrtle", "soft-rush", "smooth-cordgrass", "southern-live-oak"]
const PORTS = [ISLAND, ISLAND, ISLAND, CUBAN, CUBAN, ISLAND, CAY, DRY, GULF, GULF, FLORIDA, CAROLINA, JAMES, DELAWARE, HUDSON, BOSTON, DELTA]
const CHANNEL = ["red-mangrove", "red-mangrove", "red-mangrove", "sea-grape", "sea-grape", "west-indian-mahogany", "kapok", "sea-grape", "coconut-palm", "coconut-palm"]
const PROFILE := 4
const Profile = preload("res://art/field/plant_profile.gd")
const Edge = preload("res://art/field/town_edge.gd")

static var radii:Dictionary={}
static func footprint(species:String,scale_factor:float)->float:
	if radii.is_empty():radii=JSON.parse_string(FileAccess.get_file_as_string("res://data/plant_radii.json"))
	return float(radii[species])*scale_factor+.12

static var models: Dictionary = {}
static func mesh(species: String, tier: int) -> Mesh:
	if tier == PROFILE: return Profile.mesh(species)
	var path = "res://art/field/" + species + ["", "-mid", "-stand"][tier] + ".glb"
	if not models.has(path):
		var scene: PackedScene = load(path)
		var obj = scene.instantiate()
		var parts = obj.find_children("*", "MeshInstance3D", true, false)
		var part = obj if obj is MeshInstance3D else parts[0]
		var resource: Mesh = part.mesh
		if tier < 2:
			for i in resource.get_surface_count():
				var original = resource.surface_get_material(i)
				if not original is StandardMaterial3D or not original.resource_name.to_lower().contains("foliage"): continue
				var leaf = ShaderMaterial.new()
				leaf.shader = preload("res://art/field/leaves.gdshader")
				leaf.set_shader_parameter("leaf_color", original.albedo_texture)
				leaf.set_shader_parameter("leaf_normal", original.normal_texture)
				leaf.set_shader_parameter("normal_strength", original.normal_scale if original.normal_enabled else 0.0)
				leaf.set_shader_parameter("tint", original.albedo_color)
				leaf.set_shader_parameter("roughness", original.roughness)
				leaf.set_shader_parameter("cutoff", original.alpha_scissor_threshold if original.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.0)
				resource.surface_set_material(i, leaf)
		models[path] = resource
		obj.free()
	return models[path]

static func group(parent: Node3D, species: String, transforms: Array, tier: int, near: float, far: float, cast_profile_shadow := false):
	if transforms.is_empty(): return
	var multi = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh(species, tier)
	multi.instance_count = transforms.size()
	for i in transforms.size(): multi.set_instance_transform(i, transforms[i])
	var node = MultiMeshInstance3D.new()
	node.name = species + "_" + str(tier)
	node.multimesh = multi
	node.visibility_range_begin = near
	node.visibility_range_end = far
	node.custom_aabb = Profile.batch_bounds(species,transforms)
	if tier == 2 or (tier == PROFILE and not cast_profile_shadow): node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

# Each near cluster switches around one shared center. Foreground, middle
# distance and backdrop use identical placement, yaw, and plant scale.
static func profile_group(parent: Node3D, species: String, plants: Array, near: float, far: float):
	if plants.is_empty(): return
	if float(Profile.bounds_for(species)[0]) < 2.5:
		group(parent,species,plants,PROFILE,near,far)
		return
	var shadow_end := minf(45.,far) if far > 0. else 45.
	group(parent,species,plants,PROFILE,near,shadow_end,true)
	if far == 0. or far > shadow_end:
		group(parent,species,plants,PROFILE,shadow_end,far)

static func tree_cluster(parent: Node3D, species: String, plants: Array, far: float):
	var cells := {}
	for pose: Transform3D in plants:
		var xy := Vector2(pose.origin.x,pose.origin.z)
		var key := Vector2i((xy/9.).floor())
		if not cells.has(key): cells[key] = []
		cells[key].append(pose)
	for cluster in cells.values():
		group(parent,species,cluster,0,0.,12.)
		group(parent,species,cluster,1,12.,24.)
		profile_group(parent,species,cluster,24.,far)

static func split_town_plants(port, species: String, poses: Array, far: float, trees: bool):
	var accessible_plants := []
	var backdrop := []
	for pose: Transform3D in poses:
		var local := Vector2(pose.origin.x,pose.origin.z)
		if port.town_edge.scenery(local): backdrop.append(pose)
		else: accessible_plants.append(pose)
	profile_group(port,species,backdrop,0.,far)
	if trees:
		tree_cluster(port,species,accessible_plants,far)
	else:
		group(port,species,accessible_plants,1,0.,15.)
		group(port,species,accessible_plants,PROFILE,15.,far)

static func town(port, trees: Array):
	var cells = {}
	for row in trees:
		if port.has_method("due") and port.due("planting survey"):await port.advance
		var pt = Vector2(row[0], row[1])
		var v = posmod(roundi(row[0] * 37.0 + row[1] * 53.0), 10)
		var profile = profile(port.id,port.atlas)
		var species = profile[7 if v < 4 else (2 if v < 8 else 0)]
		if port.plan.has("district") and row.size()==7 and row[6] is bool:species="coconut-palm" if row[6] else profile[2]
		var spread=footprint(species,row[3])
		if port.plan.has("district") and row.size()==7 and row[6] is bool:
			spread=minf(spread,1.1 if row[6] else 2.0)
		if intersects_service(port,pt,spread) or not port.town_edge.clear_of_frontages(pt,spread):continue
		if row.size()>5 and row[5] and not port.town_edge.scenery(pt):port.occupy(pt,Vector2(.51,.51),0.)
		var key = Vector2i((pt / 36.0).floor())
		if not cells.has(key): cells[key] = {}
		if not cells[key].has(species): cells[key][species] = []
		var h = port.ground(pt)
		var tr = Transform3D(Basis(Vector3.UP, row[4]).scaled_local(Vector3.ONE * float(row[3])), Vector3(pt.x, h -0.045, pt.y))
		cells[key][species].append(tr)
	for patch in cells.values():
		for species in patch:
			if port.has_method("due") and port.due("tree group"):await port.advance
			split_town_plants(port, species, patch[species], 840., true)

static var garden_rows
static func yards(port):
	if garden_rows==null:garden_rows=JSON.parse_string(FileAccess.get_file_as_string("res://data/arbor_yards.json"))
	var rows = garden_rows[int(port.atlas.ports[port.id].get("template",port.id))]
	var patches = {}
	for row in rows:
		if port.has_method("due") and port.due("planting survey"):await port.advance
		var p = Vector2(row[0], row[1])
		var y: float = port.ground(p)
		if intersects_service(port,p,footprint(row[2],row[3])) or y < 0.48 or not port.town_edge.clear_of_frontages(p,footprint(row[2],row[3])): continue
		var key = Vector2i((p / 24.0).floor())
		if not patches.has(key): patches[key] = {}
		var species: String = row[2]
		if not patches[key].has(species): patches[key][species] = []
		patches[key][species].append(Transform3D(Basis(Vector3.UP, row[4]).scaled_local(Vector3.ONE * row[3]), Vector3(p.x, y -0.01, p.y)))
	for cell in patches.values():
		for species in cell:
			if port.has_method("due") and port.due("garden group"):await port.advance
			split_town_plants(port, species, cell[species], 68., false)

static func profile(id:int,atlas)->Array:
	if id<17:return PORTS[id]
	var port=atlas.ports[id]
	if id>=49:
		if absf(port.lat)>43.:return BOSTON
		if port.style=="muscat":return DRY
		if absf(port.lat)>31.:return CAROLINA
		return ISLAND
	if port.name in ["Callao","Arica","Puerto Madryn","Valparaíso"]:return DRY
	if port.lat < -30.:return BOSTON
	return ISLAND if id%2 else GULF

static func intersects_service(port,pt:Vector2,spread:float)->bool:
	for room in port.plan.get("waterfront",{}).values():
		if (room.shape as Rect2).grow(maxf(.5,spread)).has_point(pt):return true
	return false
