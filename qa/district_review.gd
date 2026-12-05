extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate()
	root.size=Vector2i(960,540)
	root.add_child(g)
	await process_frame
	g.inspecting=true
	var filter=OS.get_environment("DISTRICT_VIEWS")
	for id in g.atlas.ports.size():
		var town:Dictionary=g.atlas.ports[id]
		if not town.city.has("district") or (filter!="" and not town.name in filter.split(",")):continue
		g.new_game(id);g.go_ashore()
		g.clock=fposmod((12.-19.16-float(town.lon)/15.)*3600.,86400.)
		var district:Dictionary=town.city.district
		for shot in ["Landing","Lane"]:
			var cam=district.cameras[shot]
			var target:Vector2=district.anchor+Vector2(cam[3],cam[5])
			g.foot=Vector2(-float(town.city.L)+minf(22.,float(town.city.L)-5.),0) if shot=="Landing" else district.anchor+Vector2(cam[0],cam[2])
			g.yaw=(target-g.foot).angle()+PI*.5
			g.pitch=.095
			g.ui.message("")
			g.hud()
			for j in 3:await process_frame
			await RenderingServer.frame_post_draw
			var file="/tmp/review/"+town.name.replace(" ","-")+"-"+shot+".jpg"
			root.get_texture().get_image().save_jpg(file,.94)
			print("CAPTURE ",file)
	quit()
