extends RefCounted

# The shared shop export bakes broken strips into its jars. Preserve the actual
# shelves, counter and architecture, then put closed pottery on their top faces.
static func shop_shell(original:Mesh,royal:=false)->ArrayMesh:
	var result:=ArrayMesh.new()
	var arrays:=original.surface_get_arrays(0)
	var vs:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var idx:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	if not royal:
		# The facade atlas stores front and rear elevations side by side.
		# The inside of the rear sash was mapped to the storefront doorway.
		var rear_sash:=AABB(Vector3(-.65,.88,-7.03),Vector3(1.30,1.43,.48))
		var rear_glass:Dictionary={}
		for i in vs.size():
			var p:=vs[i]
			if rear_sash.has_point(p) and is_equal_approx(p.z,-6.871) and uv[i].y<.5 and uv[i].x>1.0/3.0:
				rear_glass[Vector2(p.x,p.y)]=uv[i]
		for i in vs.size():
			var p:=vs[i]
			if not rear_sash.has_point(p):continue
			var coord:=uv[i]
			var corner:=Vector2(p.x,p.y)
			# Some palettes have one flat-color triangle and one projected triangle.
			# Give both the glass coordinates from the corresponding outer corner.
			if is_equal_approx(p.z,-6.855) and rear_glass.has(corner):
				uv[i]=rear_glass[corner]
			elif coord.x<1.0/3.0 and coord.y<.5:
				uv[i]=coord+Vector2(1.0/3.0,0.)
		arrays[Mesh.ARRAY_TEX_UV]=uv
	var kept:=PackedInt32Array()
	for j in range(0,idx.size(),3):
		# Test the complete face against the free space above each board. Cutting
		# by centroid left pieces of jugs behind and punched holes in shelf posts.
		var a:=vs[idx[j]]
		var b:=vs[idx[j+1]]
		var c:=vs[idx[j+2]]
		var lo:=a.min(b).min(c)
		var hi:=a.max(b).max(c)
		# The old vessel bases are coplanar with the counter, including the
		# separate ceramic atlas band in Port Royal's high-detail model.
		var small_base:=hi.x-lo.x<.6 and hi.z-lo.z<.6 and (not royal or uv[idx[j]].y>.93)
		var counter:=lo.x>=-2.42 and hi.x<=2.42 and lo.z>=-4.47 and hi.z<=-3.53 and lo.y>=1.109 and (hi.y>1.116 or small_base) and hi.y<1.96
		var rack:=(lo.x>.81 and hi.x<3.58) or (lo.x> -3.58 and hi.x<-.81)
		if rack and lo.z>=-6.56 and hi.z<=-6.085:
			var level:=floori((lo.y-.25)/.48)
			var top:=.26+.48*level
			rack=level>=0 and level<=3 and lo.y>=top-.003 and (hi.y>top+.005 or small_base) and hi.y<top+.42
		else:rack=false
		if counter or rack:continue
		kept.append(idx[j]);kept.append(idx[j+1]);kept.append(idx[j+2])
	arrays[Mesh.ARRAY_INDEX]=kept
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	result.surface_set_material(0,original.surface_get_material(0))
	return result

# Profile in metres, turned around the vertical axis. Bottom face touches shelf.
static var pottery:Dictionary={}

static func make_pot(shape:int)->ArrayMesh:
	if pottery.has(shape):return pottery[shape]
	var profile:PackedVector2Array=[Vector2(0,0),Vector2(.083,0),Vector2(.094,.012),Vector2(.115,.06),
		Vector2(.124,.13),Vector2(.117,.172),Vector2(.088,.202),Vector2(.067,.214),
		Vector2(.067,.231),Vector2(.078,.236),Vector2(.077,.247),Vector2(.057,.25),
		Vector2(.054,.235),Vector2(.046,.211),Vector2(0,.206)]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=[Color("#8a542e"),Color("#575c35"),Color("#75503c")][shape]
	mat.roughness=.44 if shape==1 else .69
	st.set_material(mat)
	for j in profile.size()-1:
		for i in 20:
			for off in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				var segment:int=i+off.x
				var r:=profile[j+off.y]
				var t:float=TAU*segment/20.
				var h:=r.y*(1.+shape*.12)
				var radius:=r.x*(1.14 if shape==0 else .82 if shape==2 else 1.)
				st.add_vertex(Vector3(cos(t)*radius,h,sin(t)*radius))
	st.generate_normals()
	st.index()
	pottery[shape]=st.commit()
	return pottery[shape]

static func furnish(parent:Node3D,pose:Transform3D):
	for shape in 3:
		var stands:Array[Vector3]=[]
		stands.append(Vector3(-1.28+shape*.57,1.116,-3.94+shape*.035))
		for side in [-1,1]:
			for shelf in range(4):
				stands.append(Vector3(side*(1.36+shape*.58),.26+shelf*.48,-6.31))
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D;batch.mesh=make_pot(shape)
		batch.instance_count=stands.size()
		for j in stands.size():
			var size:=.9+.15*sin(j*7.+shape)
			batch.set_instance_transform(j,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),stands[j]))
		var node:=MultiMeshInstance3D.new()
		node.name="ProvisionJars%d"%shape;node.multimesh=batch;node.transform=pose;node.visibility_range_end=32.
		parent.add_child(node)
