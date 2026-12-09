extends RefCounted
# Only external inspections can switch. Working vessels keep full detail and
# AI uses the existing, separately profiled traffic rigs.
static func scene(rig:Node,path:String)->PackedScene:
	var tier:int=rig.get_parent().get_meta("art_tier",0)
	if not tier:return load(path)
	return load(path.get_base_dir()+"_lod"+str(tier)+"/"+path.get_file())

static func choose(pixels:float,previous:int)->int:
	if pixels<300. or previous==2 and pixels<370.:return 2
	if pixels<760. or previous>0 and pixels<850.:return 1
	return 0

# Build the donor using the same class fitting and sail cuts. Copy meshes only,
# keeping the live nodes, materials, hinge transforms, layers and attachment refs.
static func inspect(ship,pixels:float)->bool:
	var old:int=ship.get_meta("art_tier",0)
	var tier:=choose(pixels,old)
	if tier==old:return true
	var other=ship.get_script().new()
	other.set_meta("art_tier",tier)
	ship.get_parent().add_child(other)
	other.build(ship.kind)
	var live=ship.get_child(1).find_children("*","MeshInstance3D",true,false)
	var source=other.get_child(1).find_children("*","MeshInstance3D",true,false)
	# Fitted lights and generated lines can change the child order. Match
	# the named imported parts independently of the generated children.
	var by_name:={}
	for part:MeshInstance3D in source:
		if part.mesh is ArrayMesh and not part.mesh.resource_local_to_scene:
			by_name[part.name]=part.mesh
	var changed:=0
	for part:MeshInstance3D in live:
		if not part.mesh is ArrayMesh or part.mesh.resource_local_to_scene or not by_name.has(part.name):continue
		var replacement:ArrayMesh=by_name[part.name]
		# The far sloop mast loses three material slots. Retain each finish
		# by authored name so it returns on the way back to full detail.
		var overrides:Dictionary=part.get_meta("fleet_finishes",{})
		for j in part.mesh.get_surface_count():
			var key:=slot(part.mesh,j)
			var mat:=part.get_surface_override_material(j)
			if mat:overrides[key]=mat
			else:overrides.erase(key)
			part.set_surface_override_material(j,null)
		part.set_meta("fleet_finishes",overrides)
		part.mesh=replacement
		for j in replacement.get_surface_count():
			var key:=slot(replacement,j)
			if overrides.has(key):part.set_surface_override_material(j,overrides[key])
		changed+=1
	if changed>0:ship.set_meta("art_tier",tier)
	other.free()
	return changed>0

static func slot(mesh:ArrayMesh,index:int)->String:
	var mat:=mesh.surface_get_material(index)
	var label:=mat.resource_name if mat else ""
	if label.is_empty():return "#"+str(index)
	var repeat:=0
	for j in index:
		var previous:=mesh.surface_get_material(j)
		if previous and previous.resource_name==label:repeat+=1
	return label+"#"+str(repeat)
