extends RefCounted
## The original ketch and sloop meshes included a closed display well and
## short ornamental ladders. Keep the surrounding timbers and their materials.

static func fit(vessel: Node3D):
	for part: MeshInstance3D in vessel.find_children("*","MeshInstance3D",true,false):
		var label := String(part.name)
		if label not in ["HatchCoaming","BulkheadsAndCompanion","Hatch carlings","Hold frames and knees"]:
			continue
		var rebuilt := ArrayMesh.new()
		var local := vessel.global_transform.affine_inverse()*part.global_transform
		for surface in part.mesh.get_surface_count():
			var arrays := part.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = local*arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array
			if arrays[Mesh.ARRAY_INDEX] != null:indices=arrays[Mesh.ARRAY_INDEX]
			if indices.is_empty():
				for i in points.size():indices.append(i)
			var retained := PackedInt32Array()
			for i in range(0,indices.size(),3):
				var a := points[indices[i]]
				var b := points[indices[i+1]]
				var c := points[indices[i+2]]
				if keep_face(label,surface,(a+b+c)/3.,minf(a.y,minf(b.y,c.y))):
					retained.append(indices[i])
					retained.append(indices[i+1])
					retained.append(indices[i+2])
			if retained.is_empty():continue
			arrays[Mesh.ARRAY_INDEX]=retained
			rebuilt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			rebuilt.surface_set_material(rebuilt.get_surface_count()-1,part.get_active_material(surface))
		for i in part.get_surface_override_material_count():part.set_surface_override_material(i,null)
		part.mesh=rebuilt

static func keep_face(label:String,surface:int,center:Vector3,low:float)->bool:
	match label:
		"HatchCoaming":
			# Port and starboard carlings and the forward head ledge. Keep the aft sill low and open.
			if surface==0:return low>1.40 and absf(center.x)>.70
			if surface==1:return low>1.70 and center.z<1.0
			return low>1.40 and center.z<-.93
		"Hatch carlings":
			if surface==1:return low>1.05 and (absf(center.x)>.50 or center.z<-.44)
			if surface==3:return absf(center.x)>.50 or center.z<-.44
			return false
		"BulkheadsAndCompanion":
			return not (surface in [2,3] and center.x>-.79 and center.x<-.06 and center.z>.38 and center.z<.95)
		"Hold frames and knees":
			# Remove redundant rungs/stringers and head beams that crossed the open companion.
			if surface==0 and absf(center.z-.08)<.77:return false
			return not (surface in [1,2] and absf(center.x)<.39 and center.z>.075 and center.z<.62)
	return true

static func remove_compass(hull:Node3D):
	var card:=hull.find_child("CompassCard",true,false)
	if card:card.free()
	var binnacle:=hull.find_child("Binnacle and compass",true,false)
	if binnacle:binnacle.free()
	var helm:=hull.find_child("HelmFurniture",true,false) as MeshInstance3D
	if not helm:return
	# The two remaining surfaces are the oak bench and its supports.
	var bench:=ArrayMesh.new()
	for i in [0,4]:
		bench.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,helm.mesh.surface_get_arrays(i))
		bench.surface_set_material(bench.get_surface_count()-1,helm.get_active_material(i))
	helm.mesh=bench
