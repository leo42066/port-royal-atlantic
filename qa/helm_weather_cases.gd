extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func run():
	var game=load("res://voyage.tscn").instantiate();root.add_child(game)
	game.set_process(false);game.set_physics_process(false);game.inspecting=true
	game.new_game(0,0,0);game.ashore=false;game.tied=false;game.helm=true
	var host=game.weather
	for scenario in ["typhoon","bering"]:
		host.configure(1691 if scenario=="typhoon" else 106)
		var world=host.world
		var geo:=Vector2(66.,-169.)
		if scenario=="bering":world.epoch_jd=ForgeAstronomy.julian(1691,10,7,0.)
		else:
			var found:=false
			for year in range(1691,1701):
				for storm in world.storms.seasons.schedule(year):
					if storm.origin_basin!="WP":continue
					for fix in storm.points:
						if fix[6]!=1 or fix[3]<76 or fix[1]<1200 or fix[1]>3500 or fix[7]!="WP" or fix[0]<6 or fix[0]>storm.points[-1][0]-6:continue
						world.epoch_jd=storm.start+float(fix[0])/24.
						var center:Dictionary=world.storms.seasons.center_at(storm,world.epoch_jd)
						geo=ForgeVoyageMap.geographic(ForgeVoyageMap.travel(ForgeVoyageMap.metres(center.geo),Vector2(center.radius_km*1000.,0.)))
						found=true;break
					if found:break
				if found:break
			if not found:failures+=1;continue
		game.p=preload("res://world/chart_projection.gd").point(geo.x,geo.y)
		game.clock=0.;host.observation_time=-INF;game.speed=0.;game.heading=.62;game.yaw=.2;game.pitch=.08
		game.ocean.wind_sea.restore({});game.deck_wetness=0.
		var low:=INF;var high:=-INF;var max_pitch:=0.
		for i in range(120):
			game.clock=float(i)
			game.update_weather(1.)
			var sea:float=game.ocean.wave(game.p,i,game.storm)
			low=minf(low,sea);high=maxf(high,sea)
			var f:=Vector2(sin(game.heading),-cos(game.heading))*3.
			max_pitch=maxf(max_pitch,absf(atan((game.ocean.wave(game.p+f,i,game.storm)-game.ocean.wave(game.p-f,i,game.storm))/6.)))
		game.write_hud();game.present_frame(.016,1.)
		var weather:Dictionary=host.sampled(game.p)
		var ok:bool=(high-low)>1. and max_pitch>.01 and game.wind_speed>19. and absf(game.vessel.position.y-(game.ocean.wave(game.p,game.clock,game.storm)-game.stow.draft_change))<.02
		ok=ok and (game.deck_wetness>.2 if scenario=="typhoon" else "SNOW" in str(weather.get("precipitation_type","")).to_upper())
		print("HELM ",scenario," geo=",geo," ",game.ui.status.text," wind_kn=",snappedf(game.wind_speed*1.94384,.1)," surface_range_m=",snappedf(high-low,.01)," max_pitch_deg=",snappedf(rad_to_deg(max_pitch),.01)," wet_deck=",snappedf(game.deck_wetness,.001)," precipitation=",weather.get("precipitation_type","")," visibility_m=",weather.visibility_m," pass=",ok)
		if not ok:failures+=1
		if OS.has_environment("PRA_CAPTURES"):
			for i in 3:await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_environment("PRA_CAPTURES")+"/"+scenario+"-helm.png")
	game.free();await process_frame;quit(int(failures>0))
