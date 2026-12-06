extends SceneTree
func _initialize():call_deferred("run")
func run():
	var kit=JSON.parse_string(FileAccess.get_file_as_string("res://globe/buildings.json"))
	var all={}
	for spec in kit.entries:
		if spec.category!="service":continue
		var ob=load(spec.scene).instantiate()
		var faces=[]
		for m in ob.get_node("Model").find_children("*","MeshInstance3D",true,false):
			if not m.material_override is ShaderMaterial:continue
			if not FileAccess.file_exists(OS.get_environment("OUT")+"/texture.png"):
				var tex=m.material_override.get_shader_parameter("surface")
				if tex:
					var im=tex.get_image()
					if im.is_compressed():im.decompress()
					im.resize(800,800);im.save_png(OS.get_environment("OUT")+"/texture.png")
			for i in m.mesh.get_surface_count():
				var data=m.mesh.surface_get_arrays(i)
				var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
				var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
				var ids=data[Mesh.ARRAY_INDEX]
				if not ids:continue
				for j in range(0,ids.size(),3):
					var p:Vector3=vertices[ids[j]];var a=vertices[ids[j+1]];var b=vertices[ids[j+2]]
					if absf(a.z-p.z)+absf(b.z-p.z)>.001 or (a-p).cross(b-p).length()<.09:continue
					var u=uv[ids[j]]
					var box=AABB(p,Vector3.ZERO).expand(a).expand(b)
					faces.append([floori(u.x*8.)+8*floori(u.y*8.),box.position.x,box.position.y,box.position.z,box.size.x,box.size.y])
		all[spec.id]=faces
		ob.free()
	FileAccess.open(OS.get_environment("OUT")+"/faces.json",FileAccess.WRITE).store_string(JSON.stringify(all))
	quit()
