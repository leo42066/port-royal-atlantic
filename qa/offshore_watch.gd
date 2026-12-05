extends SceneTree
func _initialize():call_deferred("watch")
func watch():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g);g.inspecting=true;g.new_game(11,0,2)
	g.set_process(false);g.set_physics_process(false)
	g.tied=false;g.ashore=false;g.helm=true;g.muted=true
	g.ui.hud.hide()
	for i in 3:
		g.p=Vector2(-3800,-31700) if i<2 else Vector2(-8200,-29000)
		g.heading=0.;g.pitch=-.076;g.yaw=-PI*.5 if i!=1 else PI*.5
		g.ocean.stream_at(g.p)
		var ts:Array[float]=[]
		var count:=0
		for key in g.ocean.coast.batches:count+=g.ocean.coast.batches[key][1].size()
		for n in 35:
			g.clock=14400.+n/30.;g._process(1./30.)
			var t:=Time.get_ticks_usec()
			await process_frame
			if n>=10:ts.append((Time.get_ticks_usec()-t)*.001)
		ts.sort()
		print("OFFSHORE ",i," tiles ",count," p50 ",ts[12]," p95 ",ts[23]," primitives ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if OS.get_environment("SHOTS")!="":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_environment("SHOTS")+str(i)+".png")
	g.queue_free();await process_frame;quit()
