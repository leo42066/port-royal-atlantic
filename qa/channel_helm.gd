extends SceneTree

const REACHES = [Vector2(-3535.65,-3629.69), Vector2(-2989.47,-3384.53), Vector2(-2623.85,-2836.18)]
var g
var failures := 0

func _initialize():call_deferred("run")

func check(ok:bool, what:String):
	print("PASS " if ok else "FAIL ",what)
	if not ok:failures+=1

func track(start:Vector2, duration:float, frames:int, output:String):
	g.p=start
	g.heading=1.99
	g.yaw=.78
	g.pitch=-.21
	g.deck=g.helm_position()
	g.clock=62600.
	g.from=0.
	g.heel=0.;g.turn=0.;g.speed=2.57;g.sail=.84;g.trim=.54
	g.tied=false;g.anchored=false;g.helm=true;g.ashore=false
	g.navigation_remainder=Vector2.ZERO;g.push_off_velocity=Vector2.ZERO
	g.ocean.stream_at(g.p);g.update_weather(0.);g._process(0.)
	var ticks_per_frame := roundi(duration*60./frames)
	var dt := 1./60.
	var phases_tested:bool = "water_drift" in g
	var max_drift := 0.
	var expected := Vector2.ZERO
	var initial:Vector2
	if phases_tested:initial=g.water_drift.offset()
	for frame in frames:
		for tick in ticks_per_frame:
			g._physics_process(dt)
			expected+=Vector2(-sin(g.from),cos(g.from))*.14*dt
		g._process(ticks_per_frame*dt)
		if phases_tested:
			var uniform_value:Vector2=g.ocean.water_mat.get_shader_parameter("surface_drift_metres")
			max_drift=maxf(max_drift,uniform_value.distance_to(initial+expected))
		if output!="":
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(output+"/%04d.jpg"%frame,.94)
	var distance:float = start.distance_to(g.p)
	print("Channel start ",start,", displacement ",distance," m, speed ",g.speed*1.94384," kn, wave height ",g.ocean.wave(g.p,g.clock,g.storm))
	check(distance>duration*1.2,"helm moves through navigable water at "+str(start))
	if phases_tested:check(max_drift<.0001,"water material tracks bounded downwind motion")
	return [g.p, g.speed, g.clock]

func run():
	seed(1691)
	g=load("res://voyage.tscn").instantiate();root.add_child(g);g.new_game(1,0,0)
	g.set_physics_process(false);g.set_process(false);g.muted=true
	g.seed_weather=1691;g.weather.configure(1691)
	g.ocean.surface_weather.reset(1691,0)
	var output := OS.get_environment("CAPTURE_DIR")
	if output!="":
		if OS.get_environment("CAPTURE_SHORT")=="1":await track(REACHES[1],1.,4,output)
		else:await track(REACHES[1],6.,120,output)
	else:
		for wet:int in [0,2]:
			g.ocean.surface_weather.reset(1691,wet)
			for start:Vector2 in REACHES:
				await track(start,6.,120,"")
		if "water_drift" in g:
			var before:PackedFloat64Array=g.water_drift.snapshot()
			check(g.write_save(),"save while underway")
			g.water_drift.restore(PackedFloat64Array());check(g.read_save(),"continue channel career")
			check(before==g.water_drift.snapshot(),"resume exact water phase")
			var cfg:=ConfigFile.new();cfg.load(g.SAVE);cfg.erase_section_key("world","water_drift");cfg.save(g.SAVE)
			check(g.read_save() and g.water_drift.offset()==Vector2.ZERO,"older career starts with a valid surface phase")
			g.menu("pause");g._physics_process(1.);check(g.water_drift.offset()==Vector2.ZERO,"pausing freezes drift")
			g.new_game(1,0,0);g.set_physics_process(false)
			g.ashore=true;g.helm=false;g.foot=g.Harbor.PIER
			var berth:Vector2=g.p;g._physics_process(.1);g._process(.1)
			check(g.water_drift.offset().length()>.0139 and g.p==berth,"pier observer sees gentle surface motion on a stationary berth")
			g.water_drift.restore(PackedFloat64Array([499.999,0.]))
			g.water_drift.advance(.02,-PI/2.)
			check(absf(g.water_drift.east+499.9982)<.000001,"periodic boundary wraps continuously")
			for scale_value:float in [.144,.21,.33,.28,.31]:
				check(is_equal_approx(roundf(1000.*scale_value),1000.*scale_value),"integer UV repeats at scale "+str(scale_value))
			var first:PackedFloat64Array
			for fps:int in [30,60,144]:
				g.water_drift.restore(PackedFloat64Array())
				for tick in 8*fps:g.water_drift.advance(1./fps,1.42)
				if fps==30:first=g.water_drift.snapshot()
				else:check(absf(g.water_drift.east-first[0])<.000001 and absf(g.water_drift.south-first[1])<.000001,"frame-rate invariant at %d fps"%fps)
	print("HELM FINISHED ",failures)
	g.queue_free();await process_frame;quit(1 if failures else 0)
