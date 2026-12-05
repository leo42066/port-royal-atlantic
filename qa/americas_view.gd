extends SceneTree
func _initialize():run.call_deferred()
func shot(g,key:String):
	g._process(.03)
	g.ui.hud.hide()
	for i in 4:
		await process_frame
		RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg(OS.get_environment("CAPTURE")+"/"+key+".jpg",.94)
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.set_process(false);g.set_physics_process(false);g.inspecting=true
	root.size=Vector2i(1152,648)
	g.new_game(18,0,2);g.tied=false;g.p=Vector2(-7295,15051);g.heading=PI;g.sail=.15;g.pitch=.05;g.yaw=0.;g.set_dest(19)
	g.weather.configure(1691)
	var c=g.panama
	await shot(g,"01-Gatun")
	c.take()
	for t in 160:c.step(1.)
	g.yaw=1.1
	await shot(g,"02-Keeper")
	for t in 189:c.step(1.)
	g.yaw=-.67
	await shot(g,"03-Chamber")
	g._process(.03)
	g.ui.hud.hide()
	print("Chamber stations ",g.p," ",c.pilots)
	c.draw(g.p,g.clock,.05)
	g.eye.position=Vector3(-7301.,81.,15121.)-g.chart_origin;g.eye.look_at(Vector3(-7284.,14.,15200.)-g.chart_origin);g.eye.fov=43
	for j in 3:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OS.get_environment("CAPTURE")+"/04-Traffic.jpg",.94)
	for i in [17,32,37,44]:
		g.new_game(i,0,2);g.yaw=-PI*.5;g.pitch=.035
		await shot(g,"Port-"+str(i))
	quit()
