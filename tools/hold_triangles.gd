extends SceneTree
# Run with the assembled game pack to bake the walking masks.
func _initialize():call_deferred("export_geometry")
func export_geometry():
	for ship in ["sloop","ketch","merchant","fluyt","galleon","escort"]:
		var folder=ship if ship in ["sloop","ketch","merchant"] else "atlantic_fleet"
		var scene=load("res://art/%s/%s_hold.glb"%[folder,ship]).instantiate()
		root.add_child(scene)
		if ship=="sloop":scene.scale.y=.87
		if ship=="ketch":load("res://art/ketch/beam.gd").fit(scene,["HoldCeilingAndSole","BulkheadsAndCompanion"])
		if ship in ["sloop","ketch"]:load("res://open_companionway.gd").fit(scene)
		var file=FileAccess.open(OS.get_environment("FLOOR_OUTPUT").path_join(ship+".bin"),FileAccess.WRITE)
		for node in scene.find_children("*","MeshInstance3D",true,false):
			if node.name=="FreightRacks" or not node.mesh:continue
			var faces:PackedVector3Array=node.global_transform * node.mesh.get_faces()
			print(ship," ",node.name," ",faces.size()/3," ",node.global_transform*node.get_aabb())
			file.store_buffer(faces.to_byte_array())
		file.close()
		scene.free()
	quit()
