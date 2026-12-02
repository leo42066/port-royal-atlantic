extends RefCounted

static func dress(root:Node3D):
	var parts:Array=root.find_children("*","MeshInstance3D",true,false)
	if root is MeshInstance3D:parts.append(root)
	for part:MeshInstance3D in parts:
		var mesh=part.mesh
		if not mesh or mesh.has_meta("ship_materials"):continue
		for index in mesh.get_surface_count():
			var source=mesh.surface_get_material(index)
			if not source is StandardMaterial3D:continue
			var kind=source.resource_name.to_lower()
			if kind not in ["deck","timber","rail","oak","iron"]:continue
			var mat:StandardMaterial3D=source.duplicate()
			if kind=="iron":
				mat.metallic=.62;mat.roughness=.65
			else:
				mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				mat.normal_enabled=true
				if kind=="deck":
					mat.albedo_texture=preload("res://assets/deck.jpg")
					mat.normal_texture=preload("res://assets/deck_n.jpg")
					mat.albedo_color=Color("#c3b6a4");mat.normal_scale=.67;mat.roughness=.78
				else:
					mat.normal_texture=preload("res://art/surfaces/brown_planks_03_nor_gl_1k.jpg")
					mat.normal_scale=.26 if kind=="rail" else .46
					mat.roughness=.58 if kind=="rail" else .83
			mesh.surface_set_material(index,mat)
		mesh.set_meta("ship_materials",true)
