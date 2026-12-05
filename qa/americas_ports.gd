extends SceneTree
func _initialize():run.call_deferred()
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.set_process(false);g.set_physics_process(false);g.inspecting=true
	var fails=0
	for i in range(17,g.atlas.ports.size()):
		g.new_game(i,0,2)
		g._process(.02)
		var town=g.ocean.harbors.get(i)
		var ok=town!=null and g.econ.board.size()>0
		var sea:Vector2=g.atlas.at(i,Vector2(110.,0))
		for j in 24:
			if g.atlas.height_at(g.p.lerp(sea,j/23.))>=-.6:ok=false
		g.set_dest((i+1)%g.atlas.ports.size())
		if g.route_points.size()<2:ok=false
		var its=g.route_points.size()
		g.set_dest(0)
		if g.route_points.size()<2:ok=false
		for key in ["office","shop","receiving","yard"]:
			if not g.atlas.ports[i].city.services.has(key):ok=false
		print("PORT ",i," ",g.atlas.ports[i].name," valid ",ok," track points ",its," / ",g.route_points.size())
		if not ok:fails+=1
		await process_frame
	print("PORT FAILURES ",fails)
	quit(fails)
