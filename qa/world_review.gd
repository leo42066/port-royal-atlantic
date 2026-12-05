extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate()
	root.size=Vector2i(960,540)
	root.add_child(g)
	await process_frame
	g.inspecting=true
	for sample in [["Port Royal","shop"],["London","office"],["Nagasaki","shop"],["Honolulu","receiving"],["Zanzibar","yard"]]:
		var id=0
		for k in g.atlas.ports.size():
			if g.atlas.ports[k].name==sample[0]:id=k;break
		g.new_game(id);g.go_ashore()
		var town:Dictionary=g.atlas.ports[id]
		g.clock=fposmod((12.-19.16-float(town.lon)/15.)*3600.,86400.)
		var spec:Dictionary=town.city.waterfront[sample[1]]
		g.foot=spec.front+Vector2(10.,0.)
		g.yaw=-PI*.5;g.pitch=.12
		for j in 6:await process_frame
		await RenderingServer.frame_post_draw
		var image=root.get_texture().get_image()
		image.save_jpg("/tmp/review/"+sample[0].replace(" ","-")+".jpg",.87)
	quit()
