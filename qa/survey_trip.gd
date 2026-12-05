extends SceneTree
func _initialize():call_deferred("watch")
func watch():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g);g.new_game(11,0,2)
	g.set_process(false);g.set_physics_process(false)
	g.p=Vector2(-5800,-32600);g.set_dest(10)
	print("chart origin error ",g.p.distance_to(g.ui.chart.track[0])," info ",g.chart_info.text)
	g.econ.make_board(11)
	var copy:Dictionary=g.econ.offers_by_port[11].duplicate(true)
	for n in 10:
		g.write_save();g.read_save();g.econ.make_board(11)
		if copy!=g.econ.offers_by_port[11]:print("REROLL ",n)
	print("BOARD ",copy==g.econ.offers_by_port[11])
	for type in 7:
		g.econ.hull=type;g.build_ship()
		print("HULL ",type," grill ",g.galley.rig.position if g.galley.rig else null)
		for m in g.vessel.find_children("*","MeshInstance3D",true,false):
			var name_l:String=str(m.name).to_lower()
			if not m.mesh:continue
			if "helm" in name_l or "compass" in name_l or "hatch" in name_l or "binnacle" in name_l or "grill" in name_l or "brazier" in name_l or "furniture" in name_l:
				print("MESH ",m.name," ",g.vessel.global_transform.affine_inverse()*m.global_transform*m.get_aabb())
	var whale=load("res://environment/humpback.tscn").instantiate();root.add_child(whale)
	for m in whale.find_children("*","MeshInstance3D",true,false):print("WHALE ",m.name," ",m.global_transform*m.get_aabb()," ",m.mesh.get_surface_count())
	whale.queue_free();g.queue_free();await process_frame;quit()
