extends RefCounted
# Add room outboard of the hatch. Its hinge, the mast steps and centreline fittings stay aligned.
static func outward(x:float)->float:
	return x+signf(x)*maxf(absf(x)-.85,0.)*.40

static func original(x:float)->float:
	return x-signf(x)*maxf(absf(x)-.85,0.)*(.4/1.4)

static func fit(root:Node3D,names:Array):
	for part:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if String(part.name) not in names:continue
		var relative:=root.global_transform.affine_inverse()*part.global_transform
		var undo:=relative.affine_inverse()
		var mesh:=ArrayMesh.new()
		for i in part.mesh.get_surface_count():
			var arrays:=part.mesh.surface_get_arrays(i)
			var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			for j in points.size():
				var point:=relative*points[j]
				if absf(point.x)<=.85:continue
				point.x=outward(point.x)
				points[j]=undo*point
				var normal:=relative.basis*normals[j]
				normal.x/=1.40
				normals[j]=(undo.basis*normal).normalized()
			arrays[Mesh.ARRAY_VERTEX]=points
			arrays[Mesh.ARRAY_NORMAL]=normals
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			mesh.surface_set_material(i,part.get_active_material(i))
		part.mesh=mesh
