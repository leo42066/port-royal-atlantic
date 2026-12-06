extends SceneTree
# Run with the exported pack and a graphical renderer. Set OUT to keep PNGs.
var failed:=0
func check(ok:bool,what:String):
	print("PASS " if ok else "FAIL ",what)
	if not ok:failed+=1

func frame(name_text:String)->Image:
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if OS.get_environment("OUT")!="":image.save_png(OS.get_environment("OUT")+"/"+name_text+".png")
	return image

func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g);g.new_game(0,0,0)
	g.set_process(false);g.set_physics_process(false);g.muted=true;g.tied=false;g.helm=true
	g.p=g.traffic.station(g.traffic.catalog[22],g.traffic.track(g.traffic.catalog[22]),.48)
	g.deck=g.helm_position()
	g.weather.configure(6)
	var times:={}
	for t in range(0,31*86400,1200):
		var sky:Dictionary=g.weather.sky(g.p,t)
		if sky.sun.y>-.18:continue
		var kind:="down" if sky.moon.y<-.20 else "full" if sky.phase>.96 and sky.moon.y>.37 and sky.moon.y<.56 else "crescent" if sky.phase<.22 and sky.phase>.04 and sky.moon.y>.12 else ""
		if kind=="" or times.has(kind):continue
		var local:Dictionary=g.weather.world.sample(g.weather.chart.chart_metres(g.p),t,2.,false)
		if local.cloud_cover>.33:continue
		times[kind]=t
		if times.size()==3:break
	check(times.size()==3,"Found actual clear full, crescent and moonset skies")
	var moments:=times.keys()
	moments.sort_custom(func(a,b):return times[a]<times[b])
	var energies:={}
	for kind in moments:
		g.clock=times[kind];g.weather.ear.cursor=g.clock
		g.update_weather(0.)
		var sky:Dictionary=g.weather.sky(g.p,g.clock)
		var moon:Vector3=sky.moon
		g.heading=atan2(moon.x,-moon.z)+PI*.50;g.yaw=-PI*.50;g.pitch=0.
		g._process(.016);g.ui.root.hide()
		var mat:ShaderMaterial=g.ocean.water_mat
		var signal_in:Vector4=mat.get_shader_parameter("moon_light")
		check(Vector3(signal_in.x,signal_in.y,signal_in.z).distance_to(g.ocean.atmosphere.celestial.moon)<.0001,"%s direction matches live sky"%kind)
		energies[kind]=signal_in.w
		if DisplayServer.get_name()=="headless":continue
		var on:=await frame(kind)
		mat.set_shader_parameter("moon_light",Vector4(moon.x,moon.y,moon.z,0.))
		var off:=await frame(kind+"-disabled")
		# Count independently altered pixels in the water below the horizon.
		var different:=0
		for y in range(int(on.get_height()*.55),on.get_height(),2):
			for x in range(0,on.get_width(),2):
				var delta:float=on.get_pixel(x,y).b-off.get_pixel(x,y).b
				if delta>.035:different+=1
		print("LUNAR ",kind," phase ",sky.phase," elevation ",rad_to_deg(asin(moon.y))," light ",signal_in.w," changed samples ",different)
		if kind=="full":check(different>60,"Lunar term adds visible wave highlights from the helm")
	check(energies.get("full",0.)>energies.get("crescent",1.)*3. and energies.get("crescent",0.)>0. and energies.get("down",1.)==0.,"Full Moon reflects more than the crescent; moonset cuts direct lunar reflection")
	g.queue_free();await process_frame;quit(1 if failed else 0)
