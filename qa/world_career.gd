extends SceneTree
func _initialize():call_deferred("start")
func start():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g);await process_frame
	var digest=FileAccess.get_sha256("user://americas-v1.cfg")
	if digest=="" or not g.read_save() or g.last_port!=15 or g.econ.money!=1335 or g.econ.packages.size()<1 or g.econ.stocks.size()!=g.atlas.ports.size():
		print("CAREER missing restored data");quit(1);return
	print("CAREER imported 0.5.2 Boston save, 1335 silver, ",g.econ.packages.size()," staged items; merchants ",g.traffic.ships.size())
	for name_text in ["Passage Fort","London","Nagasaki","Honolulu"]:
		var id=-1
		for i in g.atlas.ports.size():
			if g.atlas.ports[i].name==name_text:id=i
		if id<0:quit(2);return
		g.new_game(id)
		await process_frame
		var initial:Vector2=g.p
		g.interact()
		if g.tied:print("CAREER tied ",name_text);quit(2);return
		for tick in 240:g._physics_process(1./60.)
		var d=g.p.distance_to(initial)
		if d<1.:print("CAREER no movement ",name_text);quit(2);return
		g.new_game(id);g.go_ashore()
		await process_frame
		g.foot=g.atlas.service_at(id,"office")
		g.interact()
		if g.page!="desk" or g.journal_page!="clerk":quit(2);return
		g.desk_cmd("sign",0)
		if g.econ.lots.is_empty() or g.econ.packages.is_empty():print("CAREER could not sign ",name_text," ",g.desk.caption.text);quit(2);return
		g.resume()
		g.dirty_loads=true
		var h=g.ocean.harbors[id]
		g.foot=g.atlas.service_at(id,"receiving")
		await process_frame
		await process_frame
		if h.loads.get_child_count()==0:print("CAREER empty bay");quit(2);return
		var obj=h.loads.get_child(0)
		var loc:Vector3=obj.position
		var entry=Vector2(loc.x,loc.z)
		for k in 16:
			var here=entry+Vector2.from_angle(float(k)*TAU/16.)*1.3
			if h.accessible(here) and g.atlas.at_receiving(id,here):g.foot=here;break
		await process_frame
		g.eye.look_at(obj.global_position)
		var msg=g.stow.handle()
		if g.econ.carry_id=="":print("CAREER pickup ",msg," ",name_text);quit(2);return
		print("CAREER depart ",name_text," ",d," m; clerk signed, hand pickup ",msg)
	if digest!=FileAccess.get_sha256("user://americas-v1.cfg"):quit(2);return
	print("CAREER previous save intact")
	quit()
