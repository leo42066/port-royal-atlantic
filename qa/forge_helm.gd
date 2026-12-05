extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g)
	g.set_process(false);g.set_physics_process(false);g.inspecting=true
	root.size=Vector2i(960,540)
	g.new_game(18,0,2);g.tied=false;g.p=Vector2(-7284,14620);g.heading=PI;g.sail=.48;g.pitch=.10;g.yaw=.48;g.set_dest(19)
	g.weather.configure(1691);g.speed=2.4;g.ui.notice_time=0.;g.yaw=0.9
	for j in 20:
		g._physics_process(1./60.)
		g._process(1./60.)
		await process_frame
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	var err=img.save_jpg(OS.get_environment("CAPTURE")+"/Colon-helm.jpg",.94)
	print("HELM ",RenderingServer.get_current_rendering_method()," ",img.get_size()," saved ",err)
	quit(int(err!=OK))
