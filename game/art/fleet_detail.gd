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
	var valid:bool=live.size()==source.size()
	if valid:
		for i in live.size():
			var part:MeshInstance3D=live[i]
			if not part.mesh is ArrayMesh or part.mesh.resource_local_to_scene:continue
			# A simplified section can merge material groups (sloop inner rail).
			# Retain the finer timber there to protect independent finishes.
			if not source[i].mesh is ArrayMesh or part.mesh.get_surface_count()!=source[i].mesh.get_surface_count():continue
			var mats:Array[Material]=[]
			for j in part.mesh.get_surface_count():mats.append(part.get_active_material(j))
			part.mesh=source[i].mesh
			for j in mats.size():part.set_surface_override_material(j,mats[j])
		ship.set_meta("art_tier",tier)
	other.free()
	return valid
