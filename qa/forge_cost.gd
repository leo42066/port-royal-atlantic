extends SceneTree
func _initialize():run.call_deferred()
func run():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g);g.set_process(false);g.set_physics_process(false);g.inspecting=true
	g.new_game(18);g.weather.configure(1691)
	for port in [1,18,32]:
		g.p=g.atlas.ports[port].p
		var runs=PackedInt64Array()
		for i in 4200:
			g.clock+=1./60.;g.p+=Vector2(.05,0.)
			var start:=Time.get_ticks_usec()
			g.update_weather(1./60.)
			var elapsed:=Time.get_ticks_usec()-start
			if i>=600:runs.append(elapsed)
		runs.sort()
		print("CPU ",g.atlas.ports[port].name," physics update_weather us p50/p95/p99 ",runs[1800],"/",runs[3420],"/",runs[3564])
	g.queue_free();await process_frame
	quit()
