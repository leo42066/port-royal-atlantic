extends "res://review/hotfix_tests/fleet_holds.gd"
# Capture the same test loads through the in-game camera. Frames only.
const FPS:=12
var frame:=0
var output:=OS.get_environment("FLEET_FRAMES")
var caption:Label

func run():
	RenderingServer.render_loop_enabled=false
	g=load("res://voyage.tscn").instantiate()
	root.add_child(g);g.voyage_music.engaged=true
	g.new_game(0,0,0);g.set_process(false);g.set_physics_process(false)
	g.muted=true;g.helm=false;g.ashore=false;g.tied=false;g.resume()
	g.p=g.atlas.at(0,Vector2(1600,0.));g.last_p=g.p;g.clock=4100.
	var overlay:=CanvasLayer.new();overlay.layer=120;root.add_child(overlay)
	caption=Label.new();overlay.add_child(caption)
	caption.add_theme_font_override("font",load("res://assets/title.ttf"))
	caption.add_theme_font_size_override("font_size",21)
	caption.add_theme_constant_override("outline_size",6)
	caption.add_theme_color_override("font_outline_color",Color("#06131e"))
	caption.add_theme_color_override("font_color",Color("#ffe4ac"))
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	caption.position=Vector2(414,15);caption.size=Vector2(846,36)
	for shot in [[0,0],[2,2],[3,1],[4,0],[5,2],[6,1],[1,2]]:
		hull=shot[0];load_case=shot[1]
		g.econ.packages.clear();g.econ.lots.clear();g.econ.hull=hull;g.build_ship()
		g.below=hull!=1;g.helm=false;g.history_valid=false
		g.below_at=g.passage.lower;g.deck=Vector2(.45,2.36)
		g.yaw=0.;g.pitch=-.24;g._process(.02)
		fill()
		for i in 50:await physics_frame
		g.stow.step(.016);g.stow.draw_cargo()
		g.ui.notice_time=0.
		caption.text=Fleet.NAMES[hull]+"   •   "+("Empty hold" if not load_case else "%d packages%s"%[g.stow.bodies.size()," on deck" if hull==1 else ""])
		var before:=frame
		match hull:
			0:
				g.below_at=Vector2(-.68,2.39)
				await shot_walk(Vector2(.58,1.83),.9,-.32,-.26)
				await shot_walk(Vector2(.55,-1.76),2.6,-.45,-.59)
				await shot_walk(Vector2(-.53,-1.78),1.3,.44,-.60)
			1:
				await shot_walk(Vector2(-.24,2.43),2.8,.20,-.46)
			2:
				g.below_at=Vector2(-1.24,-3.88);g.yaw=2.68
				await shot_walk(Vector2(-1.57,-.80),2.35,2.95,-.32)
				await shot_walk(Vector2(-1.57,2.48),2.4,2.68,-.31)
				await shot_walk(Vector2(0,2.54),1.2,PI,-.28)
				await shot_walk(Vector2(0,4.36),1.6,3.73,-.40)
			3:
				g.below_at=Vector2(1.88,4.7);g.yaw=-.54
				await shot_walk(Vector2(1.88,.37),3.4,-.38,-.42)
			4:
				g.below_at=Vector2(-2.,-4.74);g.yaw=2.7
				await shot_walk(Vector2(2.,-4.74),3.2,3.62,-.19)
			5:
				g.below_at=Vector2(2.68,8.27);g.yaw=-1.22
				await shot_walk(Vector2(2.68,7.83),1.4,-.34,-.28)
				await shot_walk(Vector2(2.68,2.2),4.0,-.46,-.39)
			6:
				g.below_at=Vector2(-1.91,3.24);g.yaw=.76
				await shot_walk(Vector2(-1.91,-1.80),3.55,.30,-.38)
		print("SHOT ",caption.text," frames ",before,"–",frame-1," end ",g.below_at if g.below else g.deck)
	await evidence()
	print("FILM FINISHED ",frame," failures=",failures)
	g.free();quit(int(failures>0))

func shot_walk(goal:Vector2,duration:float,bearing:float,tilt:float):
	var steps:=roundi(FPS*duration)
	var yaw0:float=g.yaw
	var pitch0:float=g.pitch
	var start:Vector2=g.below_at if g.below else g.deck
	for k in steps:
		var u:=float(k+1)/steps
		var target:=start.lerp(goal,u)
		var diff:Vector2=target-(g.below_at if g.below else g.deck)
		g.apply_walk((diff*FPS/(1.8 if g.below else 2.6)).limit_length(),1./FPS)
		g.yaw=lerp_angle(yaw0,bearing,smoothstep(0.,1.,u))
		g.pitch=lerpf(pitch0,tilt,smoothstep(0.,1.,u))
		g.clock+=1./FPS;g.history_valid=false
		g.stow.step(1./FPS);g._process(1./FPS)
		await process_frame
		RenderingServer.force_draw(false)
		var img=root.get_texture().get_image()
		check(img.save_jpg(output.path_join("%04d.jpg"%frame),.94)==OK,"frame write")
		frame+=1
	if g.below:check(g.below_at.distance_to(goal)<.10,"walkthrough endpoint "+str(g.below_at)+" wanted "+str(goal))

# Actual deck camera, surface weather and unmodified traffic assemblies.
func evidence():
	var folder:=output.path_join("inspection")
	DirAccess.make_dir_recursive_absolute(folder)
	# Select actual rain from the hosted weather simulator at this location.
	var wet_seed:=1691
	var dry_seed:=1691
	var best:=-1.
	var least:=2.
	for weather_seed in range(1691,1771):
		g.weather.configure(weather_seed)
		g.weather.advance(0.,4100.)
		var shower:float=g.weather.sample(g.p).x
		if shower>best:
			best=shower
			wet_seed=weather_seed
		if shower<least:
			least=shower
			dry_seed=weather_seed
		if best>.17 and least<.01:break
	print("DECK rain sample ",best," dry ",least)

	for i in 7:
		g.econ.packages.clear();g.econ.lots.clear()
		g.econ.hull=i;g.build_ship()
		g.deck=g.helm_position();g.helm=true;g.below=false;g.ashore=false
		g.angling.saved_equipment();g.yaw=0.;g.sail=.65;g.trim=.43
		for mode in ["helm","rain","night","traffic"]:
			var night:bool=mode=="night"
			var rain:bool=mode=="rain"
			g.clock=18600. if night else 4100.
			g.weather.configure(wet_seed if rain else dry_seed)
			g.deck_wetness=.96 if rain else .0
			g.update_weather(.1)
			g.econ.gear.lit=night
			g.pitch=-.42 if rain or night else -.035
			g.history_valid=false
			g.ui.notice_time=0.
			g._process(.1)
			var npc=null
			if mode=="traffic":
				npc=Fleet.new();g.add_child(npc);npc.build(i,false)
				npc.global_transform=g.vessel.global_transform
				npc.position=g.vessel.to_global(Vector3(2.2*Fleet.LENGTH[i],0.,-8.))
				npc.animate(.5,.4,1.17,.88,2.)
				g.eye.look_at(npc.to_global(Vector3.UP*(.32*Fleet.LENGTH[i])),Vector3.UP)
			caption.text=Fleet.NAMES[i]+"   •   "+mode.capitalize()
			await process_frame
			RenderingServer.force_draw(false)
			var img=root.get_texture().get_image()
			check(img.save_jpg(folder.path_join("%d-%s.jpg"%[i,mode]),.95)==OK,"deck proof")
			if npc:npc.free()
			print("DECK ",i," ",mode," wet=",g.deck_wetness," lamps=",g.ship_lamps.lights.size())
