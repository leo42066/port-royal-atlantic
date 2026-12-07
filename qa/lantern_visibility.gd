extends SceneTree
func _initialize():call_deferred("run")
func image_now()->Image:
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func run():
	var cam=Camera3D.new();cam.far=4000.;cam.fov=73.;root.add_child(cam);cam.current=true
	var env=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#15232d")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_energy=.12;cam.environment=env
	var tr=load("res://traffic.gd").new();root.add_child(tr);tr.distant_material.shader=load("res://environment/distant-wick.gdshader")
	var fail:=0
	var field=preload("res://weather/hosted_voyage.gd").new()
	field.configure(1691)
	var cases:Array=[]
	for c in [[500.,0.,60000.],[1000.,45.,60000.],[2100.,90.,60000.],[2100.,180.,60000.],[2505.,90.,60000.],[500.,90.,1500.],[2100.,90.,220.],[1000.,90.,3000.]]:
		cases.append([c[0],c[1],{"visibility_m":c[2]},-.12,"controlled"])
	for observation in [[Vector2(29.9,-81.3),443,"Augustine rain"],[Vector2(58.,-166.),679,"Bering fog"],[Vector2(42.35,-71.04),45,"Boston daylight"]]:
		var metres=ForgeVoyageMap.metres(observation[0])
		var at:float=observation[1]*3600.
		var air:Dictionary=field.world.sample(metres,at,2.)
		var solar:float=field.world.sky_at(metres,at).sun.y
		cases.append([500.,90.,air,solar,observation[2]])
		print("FORGE LAMP ",observation[2]," · liquid mm/h=",air.liquid_mm_h," fog=",air.fog," visibility m=",air.visibility_m," sun=",solar)
	for k in 7:
		var ship=tr.build_model(k);ship.show()
		var lamp=ship.get_node("SternLight");lamp.illumination(-.12,600.)
		var lights=[lamp.get_node("DistantWick"),lamp.get_node("BowWick")]
		for config in cases:
			var vis:float=config[2].visibility_m
			var dist:float=config[0];var angle:=deg_to_rad(float(config[1]))
			cam.position=Vector3(sin(angle)*dist,3.,cos(angle)*dist);cam.look_at(Vector3(0,3,0))
			for wick in lights:wick.hide()
			var off:Image=await image_now()
			tr.update_lanterns(ship,config[3],600.,config[2])
			var on:Image=await image_now()
			var delta:=0
			for wick in lights:
				var scale_to_image:=Vector2(on.get_size())/root.get_visible_rect().size
					var point:=Vector2i(cam.unproject_position(wick.global_position)*scale_to_image)
				for y in range(point.y-8,point.y+9):
					for x in range(point.x-8,point.x+9):delta=maxi(delta,on.get_pixel(x,y).r8-off.get_pixel(x,y).r8)
			if (vis==60000. and dist<2500. and delta<8) or (dist>2500. and delta>2) or (vis==220. and delta>3):fail+=1
			if config[4]=="Augustine rain" and (delta<3 or delta>145):fail+=1
			if config[4]=="Bering fog" and delta<2:fail+=1
			if config[4]=="Boston daylight" and delta>1:fail+=1
			print("LANTERN ",k,",",dist,",",config[1],",",vis,",",delta,",",config[4])
			if k==3 and dist==1000. and vis==60000. and OS.has_environment("CAPTURE"):on.save_jpg(OS.get_environment("CAPTURE")+"/lantern-1000m.jpg",.96)
		ship.free()
	print("LANTERN failures=",fail)
	quit(int(fail>0))
