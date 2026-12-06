extends SceneTree
func _initialize():call_deferred("run")
func run():
	for detail in [true,false]:
		for i in 7:
			var v=load("res://fleet.gd").new();root.add_child(v);v.build(i,detail)
			var high=Vector3.ZERO;var part=""
			for m in v.find_children("*","MeshInstance3D",true,false):
				if not m.mesh or not m.is_visible_in_tree():continue
				for j in m.mesh.get_surface_count():
					for pt in m.mesh.surface_get_arrays(j)[Mesh.ARRAY_VERTEX]:
						var p:Vector3=m.to_global(pt)
						if absf(p.x)<.18 and p.y>high.y:high=p;part=m.name
			print("TOP ",i," ",detail," ",part," ",high)
			v.free()
	quit()
