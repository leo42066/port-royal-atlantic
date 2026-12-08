extends SceneTree
const ChartProjection=preload("res://world/chart_projection.gd")
func _initialize():call_deferred("run")
func run():
	var game=load("res://voyage.tscn").instantiate()
	root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.inspecting=true
	game.new_game(0,0,0);game.muted=true;game.tied=false;game.ashore=false;game.helm=true
	var windward:=OS.has_environment("PRA_WINDWARD")
	game.p=ChartProjection.point(19.65,-74.10) if windward else ChartProjection.point(26.,-72.);game.sail=.08;game.history_valid=false
	game.ocean.stream_at(game.p)
	var host=game.weather
	var point:Vector2=host.chart.chart_metres(game.p)
	var cases:=["Moon"] if windward else ["Stars","Moon"]
	var width:=OS.get_environment("PRA_WIDTH").to_int()
	if width<1:width=3840
	var out:=OS.get_environment("PRA_CAPTURES")
	for scene in cases:
		var best:=INF
		var selected_time:=0.
		var selected_seed:=0
		for seed_value:int in [1691,106,43,123,6,117]:
			host.configure(seed_value)
			if not windward:host.world.epoch_jd=ForgeAstronomy.julian(1691,9,1,0.)
			for hour in range(0 if windward else 24*18,24*31 if windward else 24*42):
				var t:=hour*3600.
				var sky:Dictionary=host.sky(game.p,t)
				if sky.sun.y>-.22 or (sky.moon.y>-.08 if scene=="Stars" else (sky.moon.y<.10 or sky.moon.y>.30)):continue
				if scene=="Moon" and sky.phase<.90:continue
				var cell:Dictionary=host.world.sample(point,t,3.,false)
				var score:float=cell.cloud_cover+2.*cell.precipitation+cell.fog
				if score<best:
					best=score;selected_time=t;selected_seed=seed_value
		if not is_finite(best):push_error("No clear night fixture");quit(2);return
		host.configure(selected_seed)
		if not windward:host.world.epoch_jd=ForgeAstronomy.julian(1691,9,1,0.)
		game.clock=selected_time
		host.advance(0.,game.clock);host.ear.cursor=game.clock
		game.ocean.reset_presentation()
		var sky:Dictionary=host.sky(game.p,game.clock)
		var moon:Vector3=sky.moon
		game.heading=atan2(moon.x,-moon.z)+.27 if scene=="Moon" else 1.2
		game.pitch=deg_to_rad(7. if scene=="Moon" else 24.);game.yaw=0.
		game.update_weather(.016)
		game.present_frame(.016,1.)
		for i in 4:await process_frame
		root.size=Vector2i(width,roundi(width*9./16.))
		game.write_hud()
		for i in 4:
			game.present_frame(.1,1.)
			await RenderingServer.frame_post_draw
		var frame:=root.get_texture().get_image()
		var path:String=out+"/Deck-"+scene+("-4K.png" if width==3840 else "-preview.png")
		var sun:Vector3=sky.sun
		var pixel:Vector2=game.eye.unproject_position(game.eye.global_position+1000.*moon) if moon.y>0. else Vector2(-1,-1)
		print("DECK ",scene," size=",frame.get_size()," fov=",game.eye.fov," seed=",selected_seed," h=",selected_time/3600.," longitude/latitude=",ForgeVoyageMap.geographic(point)," cloud/fog score=",best," sun_alt=",rad_to_deg(asin(sun.y))," moon_alt=",rad_to_deg(asin(moon.y))," phase=",sky.phase," moon_px=",pixel," sky mode=",game.ocean.environment.background_mode)
		if frame.save_png(path)!=OK or frame.get_size()!=root.size:quit(3);return
	game.free();await process_frame;quit()
