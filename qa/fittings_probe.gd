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
	var failures:=0
	for type in 7:
		g.econ.hull=type;g.build_ship()
		var rig=g.galley.rig
		var hs:Vector2=rig.half_size
		var volume:=AABB(rig.position+Vector3(-hs.x,.045,-hs.y),Vector3(hs.x*2.,.47,hs.y*2.))
		for m in g.vessel.find_children("*","MeshInstance3D",true,false):
			if not m.mesh or rig.is_ancestor_of(m):continue
			var tr:Transform3D=g.vessel.global_transform.affine_inverse()*m.global_transform
			if not volume.intersects(tr*m.get_aabb()):continue
			var faces:PackedVector3Array=m.mesh.get_faces()
			for i in range(0,faces.size(),3):
				var a:Vector3=tr*faces[i];var b:Vector3=tr*faces[i+1];var c:Vector3=tr*faces[i+2]
				if volume.intersects_segment(a,b)!=null or volume.intersects_segment(a,c)!=null or volume.intersects_segment(c,b)!=null:
					failures+=1;print("HIT ",type," ",m.name);break
	var harbor=g.ocean.harbors.get(11)
	if not harbor:g.ocean.stream_at(g.atlas.ports[11].p);harbor=g.ocean.harbors[11]
	for v in harbor.plan.buildings:
		if str(v[0]).begins_with("house"):continue
		var mesh=harbor.mesh_for(v[0])
		print("BUILD ",v[0]," ",mesh.get_aabb()," surfaces ",mesh.get_surface_count())
	g.queue_free();await process_frame;print("Intersections ",failures);quit(int(failures>0))
