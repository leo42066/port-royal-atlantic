extends SceneTree
func _initialize():call_deferred("run")

func run():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g)
	g.new_game(12,0,2)
	g.set_process(false)
	g.set_physics_process(false)
	g.go_ashore()
	var receiving:Vector2=g.atlas.service_at(12,"receiving")
	g.foot=receiving
	g._process(.05)
	var harbor=g.ocean.harbors[12]
	var lot:Dictionary={"id":934,"good":"Shipyard tools","lb":105,"qty":8,"barrels":0,"origin":12,"dest":0,"done":0,"private":false,"staged":0,"hand":0,"aboard":0}
	g.econ.lots.append(lot)
	for i in 8:g.econ.create_piece(lot,i,"staged")
	g.econ.recount(lot)
	var fetched:=0
	var obstructions:=0
	for i in 8:
		g.foot=receiving
		g.dirty_loads=true
		g._process(.02)
		for j in 30:
			var at:Vector2=receiving+Vector2.RIGHT*(j/10.)
			var previous:=at+Vector2.RIGHT*.15
			var observer:Vector2=g.atlas.at(12,at)
			for resident in harbor.people:resident.update_actor(i*30.+j,Vector3(observer.x,2.,observer.y))
			if harbor.person_blocks(at,previous):obstructions+=1
		if harbor.loads.get_child_count()==0:break
		var obj=harbor.loads.get_child(0)
		g.eye.look_at(obj.global_position)
		g.stow.handle()
		if g.econ.carry_id=="":break
		fetched+=1
		var box:Dictionary=g.econ.packages[g.econ.carry_id]
		g.econ.move_piece(box,"lost")
		g.stow.sync()
	print("Jamestown warehouse actual pickups ",fetched,"/8 · occupied approach samples ",obstructions,"/240")
	g.queue_free()
	await process_frame
	quit(0 if fetched==8 and obstructions==0 else 1)
