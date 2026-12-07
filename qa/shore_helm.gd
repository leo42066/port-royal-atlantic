extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.inspecting=true;g.muted=true;g.new_game(0,0,0);g.set_process(false);g.set_physics_process(false)
	var a=g.atlas;var best:=-INF;var site:=Vector2.ZERO;var inland:=Vector2.RIGHT
	for ray in 60:
		var dir:=Vector2.from_angle(ray*TAU/60.)
		var prev:float=a.height_at(a.ports[0].p+dir*360)
		for step in range(362,1500,2):
			var place:Vector2=a.ports[0].p+dir*step
			var h:float=a.height_at(place)
			if prev<0. and h>=0.:
				var slope:=Vector2(a.height_at(place+Vector2(2,0))-a.height_at(place-Vector2(2,0)),a.height_at(place+Vector2(0,2))-a.height_at(place-Vector2(0,2)))*.25
				var score:=-absf(slope.length()-.14)
				if score>best and a.height_at(place-slope.normalized()*16.) < -1.:
					best=score;site=place;inland=slope.normalized()
			prev=h
	if best==-INF:quit(1);return
	g.p=site-inland*13.;g.heading=atan2(inland.x,-inland.y);g.yaw=0.;g.pitch=-.16
	g.tied=false;g.helm=true;g.history_valid=false
	for sample in [["daylight",900.],["night",39600.]]:
		g.clock=sample[1];g.weather.advance(0.,g.clock);g.update_weather(.1);g.present_frame(.1,1.);g.write_hud()
		for j in 5:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(OS.get_environment("CAPTURE")+"/shore-"+sample[0]+".jpg",.94)
		print("SHORE ",sample[0]," sun=",g.ocean.atmosphere.celestial.sun.y," depth=",a.height_at(g.p))
	g.free();await process_frame;quit()
