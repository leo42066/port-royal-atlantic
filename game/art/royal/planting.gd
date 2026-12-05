extends Node3D
const Flora=preload("res://art/field/flora.gd")
const TREES=["west-indian-mahogany","sea-grape","west-indian-mahogany","coconut-palm","coconut-palm"]
const MASK = preload("res://art/royal/planting.png")
const CELL = 18
var mask: Image
var clumps: Array[Mesh] = []
var cells = {}
var last = Vector2i(99999, 99999)
var harbor

func initialize(port):
	harbor = port
	mask = MASK.get_image()
	if mask.is_compressed(): mask.decompress()
	var mat = ShaderMaterial.new(); mat.shader = preload("res://shaders/royal_grass.gdshader")
	for i in 3: clumps.append(preload("res://art/field/flora.gd").mesh(["sea-oats", "beach-morning-glory", "sea-oats"][i], 1))
	var layout = JSON.parse_string(FileAccess.get_file_as_string("res://data/royal_gardens.json"))
	var patches = {}
	for row in layout.trees:
		var at = Vector2(row[0], row[1])
		var kind = int(row[2]); var cell = Vector2i((at / 48.0).floor())
		if not harbor.town_edge.clear_of_frontages(at,Flora.footprint(TREES[kind],row[3])):continue
		var key = Vector3i(cell.x, cell.y, kind)
		if not patches.has(key): patches[key] = []
		patches[key].append(Transform3D(Basis(Vector3.UP, row[4]).scaled_local(Vector3.ONE * row[3]), harbor.position3(at, harbor.ground(at) -0.09)))
		if not harbor.town_edge.scenery(at):
			harbor.occupy(at, Vector2.ONE * (0.5 if kind < 3 else 0.39), 0.0)
	var flora = preload("res://art/field/flora.gd")
	for key in patches:
		var species = TREES[key.z]
		flora.split_town_plants(harbor,species,patches[key],590.,true)
	patches.clear()
	for row in layout.shrubs:
		var at = Vector2(row[0], row[1]); var cell = Vector2i((at / 32.0).floor())
		if not harbor.town_edge.clear_of_frontages(at,Flora.footprint("sea-grape",row[2]*.27)):continue
		if not patches.has(cell): patches[cell] = []
		patches[cell].append(Transform3D(Basis(Vector3.UP, row[3]).scaled_local(Vector3.ONE * row[2] * 0.27), harbor.position3(at, harbor.ground(at) -0.06)))
	for group in patches.values(): flora.split_town_plants(harbor,"sea-grape",group,65.,false)

func blades(variant: int, mat: Material) -> Mesh:
	var rng = RandomNumberGenerator.new(); rng.seed = 761 + variant
	var st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_material(mat)
	for i in 23:
		var angle = rng.randf() * TAU; var dir = Vector3(cos(angle), 0, sin(angle)); var across = Vector3(-dir.z, 0, dir.x)
		var root = dir * rng.randf_range(0.01, 0.32); var height = rng.randf_range(0.12, 0.4); var reach = rng.randf_range(0.1, 0.31); var width = rng.randf_range(0.004, 0.013)
		var mid = root + Vector3.UP * height * 0.72 + dir * reach * 0.29; var tip = root + Vector3.UP * height + dir * reach; var tint = rng.randf()
		var points = [root - across * width, root + across * width, mid - across * width * 0.52, mid + across * width * 0.52, tip]
		for index in [0, 2, 1, 1, 2, 3, 2, 4, 3]:
			st.set_normal((Vector3.UP * 0.83 + dir * 0.38).normalized()); st.set_uv(Vector2(tint, [0.0, 0.0, 0.65, 0.65, 1.0][index])); st.add_vertex(points[index])
	st.index(); return st.commit()

func stream(at: Vector2):
	var center = Vector2i((at / CELL).floor())
	if center == last: return
	last = center
	for cell in cells.keys():
		if(cell - center).abs().x > 3 or(cell - center).abs().y > 3:
			if is_instance_valid(cells[cell]): cells[cell].queue_free()
			cells.erase(cell)
	for z in range(-3, 4):
		for x in range(-3, 4):
			var key = center + Vector2i(x, z)
			if not cells.has(key): cells[key] = make_patch(key)
func make_patch(cell: Vector2i):
	var corner = Vector2(cell) * CELL
	if not Rect2(-570, -449, 640, 898).has_point(corner): return null
	var rng = RandomNumberGenerator.new(); rng.seed = hash(cell)
	var list = []
	for i in 46:
		var at = corner + Vector2(rng.randf(), rng.randf()) * CELL
		var pixel = Vector2i(((at + Vector2(550, 425)) * 2.0).floor())
		if pixel.x < 0 or pixel.y < 0 or pixel.x >= mask.get_width() or pixel.y >= mask.get_height(): continue
		var cover = mask.get_pixelv(pixel)
		if cover.r < 0.47 or cover.g < 0.2 or rng.randf() > cover.g * 0.94: continue
		var scale_m = rng.randf_range(0.18, 0.46) * smoothstep(0.1, 0.76, cover.g)
		if not harbor.town_edge.clear_of_frontages(at,Flora.footprint("sea-oats",scale_m*1.05)):continue
		list.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(1.05, 0.86, 1.05) * scale_m), harbor.position3(at, harbor.ground(at) + 0.016)))
	if list.is_empty(): return null
	var patch := Node3D.new()
	add_child(patch)
	var species: String = ["sea-oats","beach-morning-glory","sea-oats"][posmod(hash(cell),3)]
	var flora = preload("res://art/field/flora.gd")
	var near_plants := []
	var scenery := []
	for pose: Transform3D in list:
		var site := Vector2(pose.origin.x,pose.origin.z)
		if harbor.town_edge.scenery(site): scenery.append(pose)
		else: near_plants.append(pose)
	flora.group(patch,species,near_plants,1,0.,13.)
	flora.group(patch,species,near_plants,flora.PROFILE,13.,53.)
	flora.group(patch,species,scenery,flora.PROFILE,0.,53.)
	return patch
