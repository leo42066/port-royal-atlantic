extends RefCounted

# Triplanar mapping keeps scale in metres across the nave, steeple and outbuildings.
static var skins:Dictionary={}
static func dress(root:Node3D):
	for mesh:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var base=mesh.mesh.surface_get_material(i)
			var key:String=base.resource_name.to_lower()
			if key not in ["timber","brick","roof","slate","stone","white","lime"]:continue
			if not skins.has(key):
				var mat:=StandardMaterial3D.new();mat.uv1_triplanar=true;mat.uv1_scale=Vector3.ONE*.42;mat.roughness=.83;mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				var stem:String={"timber":"brown_planks_03","brick":"brick_wall_001","roof":"brown_planks_03","slate":"roof_tiles_14","stone":"","white":"plastered_wall_02","lime":"plastered_wall_02"}[key]
				if stem=="":
					mat.albedo_texture=preload("res://assets/stone.jpg");mat.albedo_color=Color("#baad97")
				else:
					var suffix:="_diffuse_1k.jpg" if key=="brick" else "_diff_1k.jpg"
					mat.albedo_texture=load("res://art/surfaces/"+stem+suffix)
					mat.normal_texture=load("res://art/surfaces/"+stem+"_nor_gl_1k.jpg");mat.normal_enabled=true;mat.normal_scale=.43
					mat.albedo_color=Color("#acb2be") if key=="slate" else Color("#a55c4e") if key=="brick" else Color("#e9dcc3") if key=="lime" else Color.WHITE
				skins[key]=mat
			mesh.set_surface_override_material(i,skins[key])
