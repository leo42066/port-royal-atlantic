extends SceneTree
# Compares the traffic slice on the same port and chart positions across packs.
func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g);await process_frame
	g.inspecting=true;g.new_game(0,0,2);g.set_process(false);g.set_physics_process(false)
	g.weather.reset(5722793)
	var fleet=g.traffic
	if "dice" in fleet:fleet.dice.seed=57841
	var clock:=83384.
	for test in ["off_lane","coastal_passage","port_royal"]:
		var data:=PackedFloat64Array()
		var peak:=0;var models:=0;var over:=0;var active:=0.;var sum:=0.
		for frame in 36000:
			var p:=Vector2(-140000.,-190000.)
			if test=="coastal_passage":p=Vector2(-4213,-31040)+Vector2(-2.,.55)*frame/60.
			elif test=="port_royal":p=g.atlas.ports[0].p
			clock+=1./60.;g.weather.advance(1./60.,clock)
			var start:=Time.get_ticks_usec()
			fleet.schedule(1./60.,p,clock,g.ocean,.0);fleet.glide(1./60.)
			var ms:float=(Time.get_ticks_usec()-start)*.001
			data.append(ms);sum+=ms;over+=int(ms>16.667)
			peak=maxi(peak,fleet.ships.size());models=maxi(models,fleet.visuals.size());active+=fleet.ships.size()
			if frame%60==0:await process_frame
		data.sort()
		print("COST %s n=%d mean=%.4f p95=%.4f p99=%.4f max=%.4f over16=%d peak=%d models=%d mean_ships=%.2f"%[test,data.size(),sum/data.size(),data[int(.95*data.size())],data[int(.99*data.size())],data[-1],over,peak,models,active/data.size()])
	quit()
