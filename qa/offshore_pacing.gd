extends SceneTree
# Fixed-step replay; isolates script CPU from presentation. Render mode samples
# the real viewport instead and also reports Godot's asynchronous GPU timing.
func _initialize():call_deferred("run")
func stats(key:String,a:Array):
	if not a:return
	a.sort()
	print("%s n=%d median=%.3f p95=%.3f p99=%.3f max=%.3f ms"%[key,a.size(),a[a.size()/2],a[int(a.size()*.95)],a[int(a.size()*.99)],a.back()])
func run():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g);await process_frame
	g.inspecting=true;g.muted=true
	g.new_game(0,-1,2)
	g.set_process(false);g.set_physics_process(false)
	g.tied=false;g.helm=false;g.p=Vector2(-4213,-31040);g.heading=deg_to_rad(258.22)
	g.sail=1.;g.trim=.14;g.speed=.825;g.clock=83384.;g.seed_weather=5722793
	g.weather.restore({"world":{"version":2,"seconds":83384.,"seed":5722793,"epoch_jd":2338686.2983333333,"preferences":[[-1e20,0.,0.]],"rain_history":[[-1e20,.25]],"paused":false}},5722793,g.clock,0.)
	for i in g.atlas.ports.size():
		if g.atlas.ports[i].name=="St. Augustine":g.set_dest(i);break
	var life=g.ocean.life
	var phys=[];var draw=[];var gpu=[];var cpu=[];var wall=[];var spawn=[];var max_step=0.;var old=Vector3.ZERO
	var frames=108000 if OS.get_environment("FRAMES")=="" else int(OS.get_environment("FRAMES"))
	var render=DisplayServer.get_name()!="headless"
	var rid=root.get_viewport_rid()
	if render:RenderingServer.viewport_set_measure_render_time(rid,true)
	var last=Time.get_ticks_usec()
	var rng=RandomNumberGenerator.new();rng.seed=933
	life.rng.seed=7351
	for i in frames:
		var phase=i%1500
		g.yaw=.45*sin(i*.006)
		if phase>300:g.apply_walk(Vector2(0.,1. if phase%240<120 else -1.),(1. if phase<900 else 1.7)/60.)
		if i%3600==90:
			var s=Time.get_ticks_usec()
			if life.begin_encounter(g.atlas,g.p,Vector2(sin(g.heading),-cos(g.heading)),true):spawn.append((Time.get_ticks_usec()-s)*.001)
		var t=Time.get_ticks_usec()
		g._physics_process(1./60.)
		var t2=Time.get_ticks_usec()
		g._process(1./60.)
		if i>60:
			phys.append((t2-t)*.001);draw.append((Time.get_ticks_usec()-t2)*.001)
		var cam:Vector3=g.vessel.to_local(g.eye.global_position)
		if i>70 and phase>2 and phase<295:max_step=maxf(max_step,cam.distance_to(old))
		old=cam
		if render or i%60==0:
			await process_frame
			if render and i>60:
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
				cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
				wall.append((Time.get_ticks_usec()-last)*.001)
			last=Time.get_ticks_usec()
		if i%3600==0:print("PROBE ",i," ",g.p," ",g.speed," ",g.from," ",g.weather.world.seconds)
	stats("physics",phys);stats("presentation",draw);stats("spawn",spawn);stats("render GPU",gpu);stats("render CPU",cpu);stats("wall",wall)
	print("stationary local camera delta ",max_step)
	quit()
