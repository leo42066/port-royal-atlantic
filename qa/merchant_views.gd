extends SceneTree
func _initialize():call_deferred("run")
func run():
	var dst:=OS.get_environment("CAPTURE")
	if dst.is_empty() or not DirAccess.dir_exists_absolute(dst):quit(2);return
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g);await process_frame
	g.inspecting=true;g.muted=true;g.new_game(0,-1,2);g.set_process(false);g.set_physics_process(false)
	g.weather.configure(5722793);g.clock=83384.;g.weather.world.advance_to(g.clock)
	var t=g.traffic
	t.dice.seed=57841
	g._process(.12)
	var s:Dictionary=t.ships[0]
	var model:Node3D=t.visuals[s.uid]
	for n in g.find_children("*","CanvasLayer",true,false):n.hide()
	g.vessel.hide()
	var rid=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	for key in ["berthed","underway"]:
		if key=="underway":
			for j in 460:
				t.schedule(1.,s.at,g.clock+j,g.ocean,g.storm,g.eye)
			g.clock+=460.;g.p=s.at;g.update_weather(.1)
		for j in 12:
			g._process(.017)
			var d:float=model.LENGTH[s.type]
			var pos:=Vector3(d*.92,3.4,d*.80)
			if key=="berthed":
				var pin:Array=t.berth(s,t.track(s),true).post
				var post=model.to_local(t.to_global(Vector3(pin[0],1.53,pin[1])))
				pos.x=signf(post.x)*d*1.05
			g.eye.fov=53.;g.eye.global_position=model.to_global(pos)
			g.eye.look_at(model.to_global(Vector3(0,d*.3,0)))
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(dst.path_join(key+".jpg"),.93)
		print("RENDER ",key," visible ",model.is_visible_in_tree()," ",s.phase," id ",s.uid," instance ",model.get_instance_id()," p ",s.at," GPU ",RenderingServer.viewport_get_measured_render_time_gpu(rid))
	quit()
