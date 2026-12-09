extends SceneTree
# Identical scripted sailing workload on both Windows game packs using the same engine.
func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.inspecting=true;g.new_game(0,0,2);g.muted=true
	g.set_process(false);g.set_physics_process(false)
	g.weather.configure(1691);g.traffic.dice.seed=973
	g.helm=true;g.ashore=false;g.tied=false;g.anchored=false;g.sail=.68;g.speed=2.4
	g.p=g.atlas.at(0,Vector2(1500.,-1200.));g.last_p=g.p;g.history_valid=false
	preload("res://career/ledger.gd").depart(g)
	var samples:=PackedFloat64Array()
	for n in 2400:
		var start:=Time.get_ticks_usec()
		g._physics_process(1./60.)
		if n>=120:samples.append(float(Time.get_ticks_usec()-start)*.001)
		if n%60==59:await process_frame
	samples.sort();print("SAILING_CPU frames=",samples.size()," p50_ms=",samples[samples.size()/2]," p95_ms=",samples[int(.95*samples.size())]," p99_ms=",samples[int(.99*samples.size())])
	g.free();await process_frame;quit()
