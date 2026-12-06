extends RefCounted
# The study landing is registered to the inner edge of the existing quay.
const ROLES={"P":"shop","W":"receiving","F":"office","Y":"yard"}
static func point(a:Array)->Vector2:return Vector2(a[0],a[2])
static func transform_point(b:Dictionary,p:Array)->Vector2:
	return b.front+Vector2(p[0]*b.scale[0],p[2]*b.scale[2]).rotated(-float(b.yaw))
static func register(ports,assets):
	var plans=JSON.parse_string(FileAccess.get_file_as_string("res://globe/districts.json"))
	for town in ports:
		for intent in plans.values():
			if town.name==intent.city:
				prepare(town,intent,assets)
				break
static func prepare(town,intent,assets):
	var city:Dictionary=town.city
	var L:float=city.L
	# The irregular edge in a study can extend seaward of its landing.
	var shift:=0.
	for b in intent.buildings:
		if ROLES.has(b.instance):
			shift=maxf(shift,float(b.at[0])+5.)
	for n in intent.street_nodes:
		if n!="S":shift=maxf(shift,float(intent.street_nodes[n][0]))
	var anchor:=Vector2(-L-12.-shift,0)
	var nodes={}
	for k in intent.street_nodes:nodes[k]=anchor+point(intent.street_nodes[k])
	nodes.S=Vector2(-L-6.4,0)
	var district={"grade":int(intent.grade),"anchor":anchor,"nodes":nodes,"edges":intent.edges,"models":{},"cameras":intent.cameras,"trees":[]}
	city.district=district
	city.waterfront={}
	city.buildings=[]
	var outlying=[]
	for old in city.markers:
		if absf(old[3])>216. or old[2]<anchor.x-215.:outlying.append(old)
	city.markers=outlying
	var planting=[]
	for old in city.trees:
		if absf(old[1])>178. or old[0]<anchor.x-178.:planting.append(old)
	for t in preload("res://world/district_trees.json").data.get(town.name,[]):
		if t[0]+anchor.x>-L-11.:continue
		planting.append([t[0]+anchor.x,t[1],0.,t[2]*.52,t[3],true,t[4]])
	city.trees=planting
	city.roads=[]
	var neighbors={}
	for e in intent.edges:
		var k:String=e[0];var v:String=e[1]
		if k.is_valid_int() or v.is_valid_int():continue
		if not neighbors.has(k):neighbors[k]=[]
		if not neighbors.has(v):neighbors[v]=[]
		neighbors[k].append(v);neighbors[v].append(k)
		street(city,nodes[k],nodes[v],3.8)
	var paths={"S":[nodes.S]};var queue=["S"]
	while queue.size():
		var key=queue.pop_front()
		for t in neighbors.get(key,[]):
			if paths.has(t):continue
			paths[t]=paths[key]+[nodes[t]]
			queue.append(t)
	for b in intent.buildings:
		var spec:Dictionary=assets[b.asset]
		var role:String=ROLES.get(b.instance,b.instance)
		var shop:=ROLES.has(b.instance)
		var front:=anchor+point(b.at)
		var ob={"front":front,"yaw":b.yaw,"scale":b.scale,"spec":spec,"floor":1.44}
		var lo=spec.bounds_open_m.min
		var hi=spec.bounds_open_m.max
		var box:=Rect2(transform_point(ob,lo),Vector2.ZERO)
		for x in [lo[0],hi[0]]:
			for z in [lo[2],hi[2]]:box=box.expand(transform_point(ob,[x,0,z]))
		if not shop and (box.end.x>-L-10.5 or box.position.x<anchor.x-174. or absf(front.y)>176.):continue
		ob.shape=box
		var center=box.get_center()
		city.buildings.append([role,front.x,front.y,-float(b.yaw),b.scale[0],b.scale[2],b.scale[1],0.,(hi[0]-lo[0])*b.scale[0],(hi[2]-lo[2])*b.scale[2],center.x,center.y])
		if not shop:
			district.models[role]=ob
			continue
		var desk:=transform_point(ob,spec.markers.Service)
		city.services[role]=[desk.x,desk.y]
		var approach:=PackedVector2Array([Vector2(-4,0)])
		for n:Vector2 in paths[b.instance]:approach.append(n)
		for n in spec.service_route.slice(1):approach.append(transform_point(ob,n))
		street(city,nodes[b.instance],transform_point(ob,spec.markers.StreetEntry),2.6)
		ob.path=approach
		city.waterfront[role]=ob
static func street(city,a:Vector2,b:Vector2,width:float):
	city.roads.append(["lane",width,0,[[a.x,a.y],[b.x,b.y]]])
static func footing(h,b,base,structure):
	var lo=b.spec.bounds_open_m.min
	var hi=b.spec.bounds_open_m.max
	var center:=transform_point(b,[(hi[0]+lo[0])*.5,0,(hi[2]+lo[2])*.5])
	var bottom:float=base-.65
	for x in [hi[0],lo[0]]:
		for z in [hi[2],lo[2]]:bottom=minf(bottom,h.ground(transform_point(b,[x,0,z]))-.4)
	structure.box("stone",Vector3(center.x,(base+bottom)*.5,center.y),Vector3((hi[0]-lo[0])*b.scale[0]-.3,base-bottom,(hi[2]-lo[2])*b.scale[2]-.3),b.yaw)
static func install(h,structure):
	var district:Dictionary=h.plan.district
	var sheets={}
	var materials={}
	var shaders={}
	var groups={}
	for b in district.models.values():
		if h.due("district model"):await h.advance
		var file:String=b.spec.scene
		if not sheets.has(file):
			var tmp=load(file).instantiate()
			var parts=[]
			for mesh in tmp.find_children("*","MeshInstance3D",true,false):
				var paint:Material=mesh.material_override
				if paint is ShaderMaterial:
					if not materials.has(paint):
						var shared=paint.duplicate()
						if not shaders.has(paint.shader):
							var shader=Shader.new()
							shader.code=paint.shader.code.replace("instance uniform","uniform")
							shaders[paint.shader]=shader
						shared.shader=shaders[paint.shader]
						materials[paint]=shared
						h.waterfront.exteriors.append(shared)
					paint=materials[paint]
				parts.append([mesh.mesh,paint,relative(mesh,tmp)])
			var boxes=[]
			for collision in tmp.find_children("*","CollisionShape3D",true,false):
				if collision.shape is BoxShape3D:boxes.append([relative(collision,tmp),collision.shape.size])
			sheets[file]=[parts,boxes]
			tmp.free()
		var floor_h:float=h.ground(b.front)
		if floor_h<.50:continue
		footing(h,b,floor_h-.07,structure)
		var scale3=Vector3(b.scale[0],b.scale[1],b.scale[2])
		var tr=Transform3D(Basis(Vector3.UP,b.yaw).scaled_local(scale3),Vector3(b.front.x,floor_h-.05,b.front.y))
		for pair in sheets[file][1]:
			var center:Vector3=(tr*pair[0]).origin
			var dim:Vector3=scale3*pair[1]
			h.occupy(Vector2(center.x,center.z),Vector2(dim.x,dim.z),-b.yaw)
		for part in sheets[file][0]:
			var key=str(part[0].get_instance_id())+str(Vector2i((b.front/96.).floor()))
			if not groups.has(key):groups[key]=[part,[]]
			groups[key][1].append(tr*part[2])
	for group in groups.values():
		if h.due("district mesh"):await h.advance
		var part=group[0]
		var instance=MultiMeshInstance3D.new()
		var mesh=MultiMesh.new()
		mesh.mesh=part[0];mesh.transform_format=MultiMesh.TRANSFORM_3D
		mesh.instance_count=group[1].size()
		for i in mesh.instance_count:mesh.set_instance_transform(i,group[1][i])
		instance.multimesh=mesh;instance.material_override=part[1]
		h.add_child(instance)
static func relative(child,parent)->Transform3D:
	var tr:Transform3D=child.transform
	child=child.get_parent()
	while child!=parent:
		tr=child.transform*tr
		child=child.get_parent()
	return tr
