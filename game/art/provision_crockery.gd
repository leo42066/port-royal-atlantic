extends RefCounted

# The shared shop export bakes broken strips into its jars. Preserve the actual
# shelves, counter and architecture, then put closed pottery on their top faces.
static func shop_shell(original:Mesh)->ArrayMesh:
	var result:=ArrayMesh.new()
	var arrays:=original.surface_get_arrays(0)
	var vs:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var idx:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var kept:=PackedInt32Array()
	for j in range(0,idx.size(),3):
		var pt:Vector3=(vs[idx[j]]+vs[idx[j+1]]+vs[idx[j+2]])/3.
		var counter:=absf(pt.x)<1.65 and absf(pt.z+4.0)<.48 and pt.y>1.117 and pt.y<1.9
		var shelves:=absf(pt.z+6.33)<.23 and absf(pt.x)>.75 and absf(pt.x)<3.50 and pt.y>.26 and pt.y<2.11
		var shelf_top:=.26+floorf((pt.y-.26)/.48)*.48
		if counter or (shelves and pt.y-shelf_top<.405):continue
		kept.append(idx[j]);kept.append(idx[j+1]);kept.append(idx[j+2])
	arrays[Mesh.ARRAY_INDEX]=kept
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	result.surface_set_material(0,original.surface_get_material(0))
	return result

# Profile in metres, turned around the vertical axis. Bottom face touches shelf.
static func make_pot(shape:int)->ArrayMesh:
	var profile:PackedVector2Array=[Vector2(.083,0),Vector2(.094,.012),Vector2(.115,.06),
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
				st.add_vertex(Vector3(cos(t)*r.x,h,sin(t)*r.x))
	st.generate_normals()
	st.index()
	return st.commit()

static func furnish(parent:Node3D,pose:Transform3D):
	for shape in 3:
		var stands:Array[Vector3]=[]
		stands.append(Vector3(-1.05+shape*.50,1.115,-4.))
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
		node.multimesh=batch;node.transform=pose;node.visibility_range_end=32.
		parent.add_child(node)
