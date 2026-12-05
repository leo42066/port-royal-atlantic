extends SceneTree
func _initialize():call_deferred("watch")
func watch():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g);g.new_game(11,0,2)
	g.set_process(false);g.set_physics_process(false);g.muted=true
	g.tied=false;g.ashore=false;g.helm=true;g.ui.hud.hide()
	g.p=Vector2(-3800,-31700);g.clock=14400.;g._process(.1)
	var point:Vector3=g.eye.global_position+Vector3(20.,0,0)
	for j in 73:
		g.clock=14400.+j*.25
		g._process(.25)
		g.eye.global_position=point
		g.eye.rotation=Vector3(-.23,-PI*.5,0.)
		await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("SHOTS")+"frame%03d.png"%j)
	g.queue_free();await process_frame;quit()
