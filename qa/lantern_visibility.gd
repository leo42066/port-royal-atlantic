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
	for k in 7:
		var ship=tr.build_model(k);ship.show()
		var lamp=ship.get_node("SternLight");lamp.illumination(-.12,600.)
		var lights=[lamp.get_node("DistantWick"),lamp.get_node("BowWick")]
		for config in [[500.,0.,60000.],[1000.,45.,60000.],[2100.,90.,60000.],[2100.,180.,60000.],[2505.,90.,60000.],[500.,90.,1500.],[2100.,90.,220.],[1000.,90.,3000.]]:
			var dist:float=config[0];var angle:=deg_to_rad(float(config[1]))
			cam.position=Vector3(sin(angle)*dist,3.,cos(angle)*dist);cam.look_at(Vector3(0,3,0))
			for wick in lights:wick.hide()
			var off:Image=await image_now()
			for wick in lights:wick.show();wick.set_instance_shader_parameter("visibility_metres",float(config[2]))
			var on:Image=await image_now()
			var delta:=0
			for wick in lights:
				var point:=Vector2i(cam.unproject_position(wick.global_position))
				for y in range(point.y-8,point.y+9):
					for x in range(point.x-8,point.x+9):delta=maxi(delta,on.get_pixel(x,y).r8-off.get_pixel(x,y).r8)
			if (config[2]==60000. and dist<2500. and delta<8) or (dist>2500. and delta>2) or (config[2]==220. and delta>3):fail+=1
			print("LANTERN ",k,",",dist,",",config[1],",",config[2],",",delta)
			if k==3 and dist==1000. and config[2]==60000. and OS.has_environment("CAPTURE"):on.save_jpg(OS.get_environment("CAPTURE")+"/lantern-1000m.jpg",.96)
		ship.free()
	print("LANTERN failures=",fail)
	quit(int(fail>0))
