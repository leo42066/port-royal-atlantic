extends SceneTree
func _initialize():call_deferred("run")
func run():
	var a=load("res://atlas.gd").new()
	a.setup()
	var c=load("res://chart.gd").new()
	c.atlas=a;c.size=Vector2(940,480);root.add_child(c)
	var start=Vector2(-4213,-31040)
	if OS.has_environment("COAST"):start=a.ports[10].p
	for i in a.ports.size():
		if a.ports[i].name=="St. Augustine":c.destination=i
	c.track=a.world.from_ship(start,c.destination,a)
	var n=int(OS.get_environment("N")) if OS.has_environment("N") else 60
	for mode in ["closed","local","world","detail","pan","zoom","toggle"]:
		c.visible=mode!="closed";c.zoom=.024;c.focus_point=start
		if mode in ["world","pan"]:c.show_region()
		if mode=="detail":c.zoom=.084
		var times=[]
		for i in n+4:
			var t=Time.get_ticks_usec()
			c.vessel=start+Vector2(.04*i,.02*i);c.heading=.08*i
			c.track[0]=c.vessel
			if mode=="pan":c.focus_point+=Vector2(1,0)/c.zoom
			if mode=="zoom":c.zoom=.0014*pow(1.45,i%19)
			if mode=="toggle":c.visible=not c.visible
			if c.has_method("refresh_live"):c.refresh_live()
			else:c.queue_redraw()
			await process_frame
			if i>=4:times.append((Time.get_ticks_usec()-t)*.001)
		times.sort()
		print(mode," median %.3f p95 %.3f max %.3f ms"%[times[n/2],times[floori(.95*n)],times.back()])
		if OS.has_environment("CAPTURE") and mode in ["local","world","detail"]:
			root.get_texture().get_image().save_png(OS.get_environment("CAPTURE")+"-"+mode+".png")
	quit()
