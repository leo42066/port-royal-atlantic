extends SceneTree
func _initialize():call_deferred("capture")
func shot(label:String):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("SHOTS")+label+".png")
func capture():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g);g.new_game(11,0,2)
	g.set_process(false);g.set_physics_process(false);g.muted=true;g.clock=14400.;g.ui.hud.hide()
	g._process(.02)
	var harbor=g.ocean.harbors[11]
	for v in harbor.plan.buildings:
		if v[0]!="receiving":continue
		var center:Vector3=harbor.to_global(Vector3(v[1],v[7]+1.6,v[2]))
		var dir:Vector3=harbor.global_basis*Vector3.BACK.rotated(Vector3.UP,-float(v[3]))
		g.eye.global_position=center+dir*6.;g.eye.look_at(center)
		await shot("warehouse")
	g.p=Vector2(-3800,-31700);g.ashore=false;g.tied=false;g.helm=true;g._process(.02)
	var n=load("res://environment/humpback.tscn").instantiate()
	g.ocean.add_child(n)
	var motion=load("res://environment/whale_motion.gd").new();motion.bind(n,false)
	n.position=Vector3(g.p.x+120.,0,g.p.y)
	g.eye.global_position=n.global_position+Vector3(14.,2.7,3.)
	g.eye.look_at(n.global_position)
	for t in [5.,20.,24.,26.,28.,19.]:
		motion.breach=t==19.
		motion.update(n,t,0.,g.ocean,g.clock,g.storm)
		await shot("whale%d"%t)
	g.queue_free();await process_frame;quit()
