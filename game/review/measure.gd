extends RefCounted
# Invoked only for an isolated diagnostic voyage. Baseline packs can
# load this same driver from a checkout via qa/frame_watch.gd.
func measure(g, frames:int, fixture_path:String, output:String=""):
	var tree:SceneTree=g.get_tree()
	var rows:=PackedStringArray()
	rows.append("Port Royal Atlantic %s | %s | %s | %s"%[ProjectSettings.get_setting("application/config/version"),RenderingServer.get_video_adapter_name(),RenderingServer.get_current_rendering_method(),tree.root.size])
	rows.append("pass,median_ms,p95_ms,driver_script_ms,max_ms,samples,render_cpu_ms,render_gpu_ms")
	g.inspecting=true
	g.new_game(12,0,2)
	g.set_process(false);g.set_physics_process(false);g.set_process_input(false);g.set_process_unhandled_input(false)
	for n in g.find_children("*","CanvasLayer",true,false):n.set_process_input(false)
	g.muted=true;g.tied=false;g.ashore=false;g.below=false
	g.heading=0.
	var af=g.ocean.atmosphere
	var f:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(fixture_path))[3]
	f.world_state.seed=int(f.world_state.seed)
	if not af.voyage.restore(f.world_state):tree.quit(2);return
	af.quality=2
	var lot={"id":919,"good":"Sailmaker’s canvas","lb":85,"qty":12,"barrels":0,"origin":12,"dest":0,"done":0,"private":false,"staged":0,"hand":0,"aboard":0}
	g.econ.lots.append(lot)
	for i in 12:
		var box:Dictionary=g.econ.create_piece(lot,i,"staged")
		box.at=Vector3(-.75 if i%2 else .75,.38+.65*(i/6),1.2-(i%6/2)*1.2)
		g.econ.move_piece(box,"hold")
	g.stow.sync()
	print("RESTORED ",f.image," cargo ",g.stow.bodies.size())
	g.yaw=deg_to_rad(f.camera_heading_deg)
	g.pitch=deg_to_rad(f.camera_elevation_deg)
	var viewport:=tree.root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	var previous:=Time.get_ticks_usec()
	for mode in ["init","dry","rain_particles","no_ocean","no_cloud_pass","no_cargo_step","no_ship","dry_again","horizon","horizon_no_ocean","horizon_rain"]:
		var timings:Array[float]=[]
		var cpu:Array[float]=[]
		var draw_cpu:Array[float]=[]
		var draw_gpu:Array[float]=[]
		if str(mode).begins_with("horizon"):g.pitch=-.1
		af.effect.enabled=mode!="no_cloud_pass"
		g.ocean.water.visible=mode not in ["no_ocean","horizon_no_ocean"]
		g.vessel.visible=mode!="no_ship"
		for n in frames:
			await tree.process_frame
			var now:=Time.get_ticks_usec()
			if n>=frames/4 or mode=="init":timings.append((now-previous)*.001)
			draw_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport))
			draw_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
			previous=now
			g.p=Vector2(f.camera_scene_xyz[0],f.camera_scene_xyz[2])+Vector2(.03,-.035)*n
			g.clock=f.world_state.seconds+n/60.
			af.voyage.seconds=g.clock
			if mode!="no_cargo_step":g.stow.step(1./60.)
			g._process(1./60.)
			if mode=="no_cargo_step":g.stow.set_paused(true)
			g.ocean.rain.visible=mode in ["rain_particles","horizon_rain"]
			if mode in ["rain_particles","horizon_rain"]:g.ocean.rain.sample_at(g.ocean.water.position,g.clock,.85,Vector3.LEFT*4.,1.)
			cpu.append((Time.get_ticks_usec()-now)*.001)
		timings.sort();cpu.sort();draw_cpu.sort();draw_gpu.sort()
		rows.append("%s,%.3f,%.3f,%.3f,%.3f,%d,%.3f,%.3f"%[mode,timings[timings.size()/2],timings[ceili(timings.size()*.95)-1],cpu[cpu.size()/2],timings.back(),timings.size(),draw_cpu[frames/2],draw_gpu[frames/2]])
		print(rows[-1])
	if output!="":
		var file:=FileAccess.open(output,FileAccess.WRITE)
		if not file:tree.quit(3);return
		file.store_string("\n".join(rows))
	tree.quit()
