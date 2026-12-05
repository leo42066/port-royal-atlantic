extends Node3D
const CELL:= 384
const HORIZON:= 9500.0
const SPACINGS:= [3, 6, 12, 24, 48, 96]
var material:= ShaderMaterial.new()
var batches:= {}
var meshes: Array[ArrayMesh] = []
var occupied:= {}
var eye_height:=5.
var eye_band:=-1
var previous:= Vector2i(999999, 999999)
var atlas
var street_archive:=ZIPReader.new()
var street_frames:Dictionary={}
var street_port:=-2

func make_grid(step_m: int) -> ArrayMesh:
	var n:= CELL / step_m
	var vertices:= PackedVector3Array()
	var indices:= PackedInt32Array()
	for row in range(n + 1):
		for col in range(n + 1): vertices.append(Vector3(col * step_m, 0, row * step_m))
	for row in n:
		for col in n:
			var a:= row * (n + 1) + col
			var b:= a + 1
			var c:= a + n + 1
			indices.append_array(PackedInt32Array([a, b, c, b, c + 1, c]))

	var perimeter:= PackedInt32Array()
	for i in n: perimeter.append(i)
	for i in n: perimeter.append(i * (n + 1) + n)
	for i in n: perimeter.append(n * (n + 1) + n - i)
	for i in n: perimeter.append((n - i) * (n + 1))
	var bottom:= vertices.size()
	for idx in perimeter: vertices.append(vertices[idx] - Vector3.UP * maxf(1.0, step_m * 0.49))
	for i in perimeter.size():
		var j:= (i + 1) % perimeter.size()
		indices.append_array(PackedInt32Array([perimeter[j], perimeter[i], bottom + i, perimeter[j], bottom + i, bottom + j]))
	var arrays: Array = []; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices; arrays[Mesh.ARRAY_INDEX] = indices
	var mesh:= ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	return mesh

func setup(world_atlas):
	atlas = world_atlas
	material.shader = preload("res://terrain/ground.gdshader")
	atlas.terrain_source.bind_material(material)
	var assets:= {"region_palette": "terrain/regions.png", "shore_layers": "terrain/bank_layers.png", "sand": "terrain/textures/shore_alb_ht.png", "gravel": "art/royal/ground/sandy_gravel_02_color.jpg", "gravel_normal": "art/royal/ground/sandy_gravel_02_normal.jpg", "rock": "terrain/textures/rock023_alb_ht.png", "royal_litter": "terrain/textures/litter_alb_ht.png", "royal_turf": "terrain/textures/ground037_alb_ht.png", "royal_cover": "art/royal/planting.png", "passage_habitat": "art/passage/estuary.png", "passage_lanes": "art/passage/lanes.png", "passage_setts": "assets/quay_cobbles.jpg", "passage_gardens": "art/passage/town_floor.png"}
	for key in assets: material.set_shader_parameter(key, load("res://" + assets[key]))
	var fort = atlas.ports[1]
	material.set_shader_parameter("passage_frame", Vector4(fort.p.x, fort.p.y, cos(fort.angle), sin(fort.angle)))
	material.set_shader_parameter("royal_axis", Vector2.from_angle(atlas.ports[0].angle))
	if street_archive.open("res://data/town_streets.zip")==OK:
		street_frames=JSON.parse_string(street_archive.read_file("frames.json").get_string_from_utf8())
	var peaks:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/pilot/peaks.json"))
	var keys = JSON.parse_string(FileAccess.get_file_as_string("res://terrain/atlas/land.json"))
	for item in keys:
		var xy = item.split(","); occupied[Vector2i(int(xy[0]), int(xy[1]))] = peaks.get(item,730.)
	for cell in atlas.expansion_peaks:
		var parts=cell.split(",")
		var key=Vector2i(int(parts[0]),int(parts[1]))
		occupied[key]=maxf(occupied.get(key,0.),atlas.expansion_peaks[cell])
	for step_m in SPACINGS: meshes.append(make_grid(step_m))

func select_streets(point:Vector2):
	var id:int=atlas.nearest(point)
	if street_port==id:return
	street_port=id
	material.set_shader_parameter("town_has_streets",false)
	var location=id
	var town:Dictionary=atlas.ports[id]
	material.set_shader_parameter("district_pier",float(town.city.L) if town.city.has("district") else -1.)
	if town.city.has("district"):
		var tile=Image.create_from_data(129,241,false,Image.FORMAT_RH,atlas.terrain_source.grades[int(town.city.district.grade)])
		material.set_shader_parameter("district_grade",ImageTexture.create_from_image(tile))
		var lane=Image.new()
		lane.load_png_from_buffer(FileAccess.get_file_as_bytes("res://globe/streets-%d.map"%int(town.city.district.grade)))
		lane.generate_mipmaps()
		material.set_shader_parameter("town_streets",ImageTexture.create_from_image(lane))
		material.set_shader_parameter("street_bounds",Vector4(-260.-town.city.L,-220.,260.,440.))
		material.set_shader_parameter("street_frame",Vector4(town.p.x,town.p.y,cos(town.angle),sin(town.angle)))
		material.set_shader_parameter("town_has_streets",true)
		material.set_shader_parameter("district_frame",Vector4(town.p.x,town.p.y,cos(town.angle),sin(town.angle)))
		return
	id=int(atlas.ports[id].get("template",id))
	if not street_frames.has(str(id)):return
	var image:=Image.new()
	if image.load_png_from_buffer(street_archive.read_file("%d.png"%id))!=OK:return
	image.generate_mipmaps()
	var f:Array=street_frames[str(id)]
	var port:Dictionary=atlas.ports[location]
	material.set_shader_parameter("town_streets",ImageTexture.create_from_image(image))
	material.set_shader_parameter("street_bounds",Vector4(f[0],f[1],f[2],f[3]))
	material.set_shader_parameter("street_frame",Vector4(port.p.x,port.p.y,cos(port.angle),sin(port.angle)))
	material.set_shader_parameter("town_has_streets",true)

func stream_near(point: Vector2):
	var bucket:= Vector2i((point / 96.0).floor())
	var band:=ceili(maxf(4.,eye_height)/4.)
	if bucket == previous and band==eye_band: return
	eye_band=band
	var tangent:=sqrt(254840.*(band*4.+2.))
	previous = bucket
	select_streets(point)
	atlas.terrain_source.focus(point)
	var camera:= (Vector2(bucket) + Vector2(0.5, 0.5)) * 96.0
	var centre:= Vector2i((camera / CELL).floor())
	var groups:= {}
	for z in range(centre.y - 25, centre.y + 26):
		for x in range(centre.x - 25, centre.x + 26):
			var peak:float=maxf(occupied.get(Vector2i(x,z),-30.), atlas.terrain_source.highest(Vector2(x*CELL,z*CELL)))
			if peak<-.8:continue
			var corner:= Vector2(x * CELL, z * CELL)
			var d:= camera.distance_to(camera.clamp(corner, corner + Vector2.ONE * CELL))
			if d > HORIZON: continue
			if d>3500. and pow(maxf(0.,d-160.-tangent),2.)/254840.>peak+4.:continue
			var in_fort:= Rect2(-4476 - CELL, -4416 - CELL, 3072 + CELL, 3072 + CELL).has_point(corner)
			var lod:= 5
			if in_fort and d < 260.0: lod = 0
			elif in_fort and d < 630.0: lod = 1
			elif d < 1200.0: lod = 2
			elif d < 2700.0: lod = 3
			elif d < 6350.0: lod = 4

			var span:= 2 if lod <= 1 else 6
			var group:= Vector3i(floori(float(x) / span), lod, floori(float(z) / span))
			if not groups.has(group): groups[group] = []
			groups[group].append(Vector3(corner.x, 0, corner.y))
	for key in batches.keys():
		if not groups.has(key):
			batches[key][0].queue_free()
			batches.erase(key)
	for key in groups:
		var positions: Array = groups[key]
		if batches.has(key) and batches[key][1] == positions: continue
		var batch: MultiMeshInstance3D
		if batches.has(key): batch = batches[key][0]
		else:
			batch = MultiMeshInstance3D.new()
			var multi:= MultiMesh.new(); multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = meshes[key.y]; batch.multimesh = multi; add_child(batch)
		batches[key] = [batch, positions]
		var multi:= batch.multimesh; multi.instance_count = positions.size()
		var bounds:= AABB(positions[0] + Vector3.DOWN * 64.0, Vector3(CELL, 730, CELL))
		for i in positions.size():
			multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, positions[i]))
			bounds = bounds.merge(AABB(positions[i] + Vector3.DOWN * 64.0, Vector3(CELL, 730, CELL)))
		multi.custom_aabb = bounds
	refresh_collision(bucket)

var collision_chunks:= {}
const PHYSICS_CELL:= 96
func refresh_collision(center: Vector2i):
	var wanted:= {}
	for z in range(center.y - 1, center.y + 2):
		for x in range(center.x - 1, center.x + 2):
			var key:= Vector2i(x, z)
			var corner:= Vector2(key) * PHYSICS_CELL
			if not occupied.has(Vector2i((corner / CELL).floor())): continue
			wanted[key] = true
			if collision_chunks.has(key): continue
			var close_to_fort:= Rect2(-4476 - PHYSICS_CELL, -4416 - PHYSICS_CELL, 3072 + PHYSICS_CELL, 3072 + PHYSICS_CELL).has_point(corner)
			var stride:= 3 if close_to_fort else 12
			var n:= PHYSICS_CELL / stride
			var points:= PackedVector3Array()
			for j in range(n + 1):
				for i in range(n + 1):
					var p:= Vector2(i, j) * stride
					points.append(Vector3(p.x, atlas.height_at(corner + p), p.y))
			var faces:= PackedVector3Array(); faces.resize(6 * n * n)
			for j in n:
				for i in n:
					var a:= j * (n + 1) + i; var b:= a + 1; var c:= a + n + 1; var k:= 6 * (j * n + i)
					faces[k] = points[a]; faces[k + 1] = points[b]; faces[k + 2] = points[c]
					faces[k + 3] = points[b]; faces[k + 4] = points[c + 1]; faces[k + 5] = points[c]
			var shape:= ConcavePolygonShape3D.new(); shape.set_faces(faces)
			var collision:= CollisionShape3D.new(); collision.shape = shape
			var body:= StaticBody3D.new(); body.position = Vector3(corner.x, 0, corner.y)
			body.add_child(collision); add_child(body); collision_chunks[key] = body
	for key in collision_chunks.keys():
		if not wanted.has(key):
			collision_chunks[key].queue_free(); collision_chunks.erase(key)
