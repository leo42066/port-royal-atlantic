extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://review.tscn").instantiate()
	root.add_child(g)
	g.ui.hide()
	var target=OS.get_environment("CAPTURE")
	for i in ([1,0] if target else [1,0,10,11,2,3,4,5,6,7,8,9]):
		if i!=g.id:g.load_city(i)
		for kind in ["harbor","lane"]:
			g.view(kind)
			var was=g.cam.transform
			g.toggle_plate()
			if not g.plate.visible or not g.plate.texture or g.plate.texture.get_width()!=1600:
				push_error("Reference toggle failed")
				quit(1);return
			g.toggle_plate()
			if g.plate.visible or not g.cam.transform.is_equal_approx(was):
				quit(1);return
			if target and i in [0,1]:
				for j in 4:await process_frame
				await RenderingServer.frame_post_draw
				var result=root.get_texture().get_image().save_jpg(target+"/%d-%s.jpg"%[i,kind],.92)
				if result!=OK:quit(1);return
			print("VIEW ",g.names[i]," ",kind)
		g.view("walk")
		await physics_frame
		g.view("fly")
	quit()
