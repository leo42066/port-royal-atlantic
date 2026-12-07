extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g);g.muted=true
	var failures:=0;var counts:=[]
	for id in [10,0,12,10]:
		g.new_game(id,0,2);g.set_process(false);g.set_physics_process(false)
		for j in 8:
			g.chart();g.ui.chart.zoom=.017+j*.02;g.resume()
		g.ocean.stream_at(g.p)
		g.write_save("manual")
		if not g.read_save():failures+=1
		g.active=true;g.resume();g.menu_cmd("title")
		for j in 3:await process_frame
		counts.append([Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),OS.get_static_memory_usage()])
		print("LIFECYCLE port=",id," orphans, static bytes=",counts[-1])
	g.free();await process_frame
	print("LIFECYCLE completed=4 failures=",failures)
	quit(int(failures>0))
