extends SceneTree
var g
var dest:=OS.get_environment("WATCH_DIR")
func _initialize():call_deferred("watch")
func capture(label:String):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dest.path_join(label+".png"))
func watch():
	g=load("res://voyage.tscn").instantiate()
	root.add_child(g)
	g.new_game(11,0,2)
	g.set_process(false);g.set_physics_process(false);g.muted=true
	var fixtures:Array=JSON.parse_string(FileAccess.get_file_as_string(get_script().resource_path.get_base_dir().path_join("trip_fixture.json")))
	var af=g.ocean.atmosphere
	af.quality=2
	for c in g.find_children("*","CanvasLayer",true,false):c.hide()
	var f:Dictionary=fixtures[-1]
	f.world_state.seed=int(f.world_state.seed)
	af.voyage.restore(f.world_state)
	g.clock=f.world_state.seconds
	g._process(.016)
	var h=g.ocean.harbors[11]
	var ship:Node3D=h.get_node("BerthedMerchant")
	g.eye.global_position=ship.to_global(Vector3(-5.2,3.2,16.))
	g.eye.look_at(ship.to_global(Vector3(0.,1.5,9.)))
	await capture("stern")
	for v in h.plan.buildings:
		if v[0]!="house0":continue
		var at:=Vector3(v[1],v[7],v[2])
		g.eye.global_position=h.to_global(at+Basis(Vector3.UP,-v[3])*Vector3(4,1.2,7))
		g.eye.look_at(h.to_global(at+Vector3.UP))
		await capture("house")
		break
	g.tied=false;g.vessel.hide()
	f=fixtures[2];f.world_state.seed=int(f.world_state.seed)
	af.voyage.restore(f.world_state)
	var pos:=Vector2(f.camera_scene_xyz[0],f.camera_scene_xyz[2])
	g.p=pos
	g.ocean.wind_sea.initialized=false;g.ocean.wind_sea.advance(1.,Vector2(11.,6.))
	g.ocean.reset_presentation()
	for n in 61:
		g.clock=f.world_state.seconds+n/3.
		g._process(.016)
		g.eye.global_position=g.vessel.global_position+Vector3(25,0,0)
		g.eye.global_position.y=3.4
		g.eye.global_rotation=Vector3(-.24,-.9,0.)
		await capture("sea-%02d"%n)
	# Fixed view towards the actual saved cell, then retire it with the
	# weather state of a different timestamp at that same physical position.
	f=fixtures[0];f.world_state.seed=int(f.world_state.seed)
	af.voyage.restore(f.world_state)
	var observer:=Vector2(f.physical_e_s_m[0],f.physical_e_s_m[1])
	var time:float=f.world_state.seconds
	var initial:Dictionary=af.voyage.sample(observer,time).cell
	var edge:=observer
	var next:Dictionary=initial
	# Find the instant that the owning cell changes at this stationary watch.
	var cut_time:=time
	for j in range(1,9001,2):
		next=af.voyage.sample(edge,time+j).cell
		if next.get("id","")!=initial.id or next.get("strength",0.)<.095:
			cut_time=time+j;break
		initial=next
	print("CUT ",cut_time," ",initial.id," -> ",next.get("id",""))
	g.eye.global_position.y=4.
	var dir:Vector2=(initial.center-edge).normalized()
	g.eye.look_at(g.eye.global_position+Vector3(dir.x,.16,dir.y))
	g.ocean.reset_presentation()
	for n in 55:
		af.set_observer(edge,g.eye.global_position)
		for j in 2:
			af.voyage.seconds=cut_time-3.+n*.5+j*.25
			af._update_frame(.25)
		await capture("cloud-%02d"%n)
	quit()
