extends SceneTree
# Run with a disposable profile, using the same profile for both processes.
# Set FORGE_FIXTURE=1 for the initial 0.5.0 process only.
func _initialize(): run.call_deferred()
var failures:=0
func check(ok:bool,label_text:String):
	print("PASS " if ok else "FAIL ",label_text)
	if not ok: failures+=1
func run():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g)
	g.set_process(false);g.set_physics_process(false)
	var path="user://americas-v1.cfg"
	if OS.get_environment("FORGE_FIXTURE")=="1":
		if FileAccess.file_exists(path):
			print("Use a new disposable profile");quit(1);return
		g.new_game(18,0,2)
		print(g.econ.accept(0))
		check(g.econ.packages.size()>0,"fixture has freight")
		g.econ.money=511
		g.p=Vector2(-7295,14625);g.heading=1.72;g.tied=false;g.speed=1.25;g.set_dest(20)
		g.clock=31290.5;g.update_weather(.1);g.weather.ear.cursor=g.clock
		g.preferences.show_section("Gameplay")
		g.preferences.probability_slider.value=65
		check(g.weather.probability==65,"slider applied")
		check(g.write_save(),"old build wrote voyage")
	else:
		var hash_before=FileAccess.get_sha256(path)
		var c=ConfigFile.new()
		if c.load(path)!=OK: quit(1);return
		check(g.read_save(),"Continue reads Americas voyage")
		g.active=true;g.resume()
		check(g.weather.probability==65,"rain preference from disk")
		var trade=c.get_value("world","trade")
		check(g.econ.money==511 and g.econ.hull==2 and g.econ.lots==trade.lots and g.econ.packages==trade.seafaring.packages,"hull, silver, accepted contract and staged packages")
		check(g.p==c.get_value("ship","p") and is_equal_approx(g.heading,1.72) and g.clock==31290.5 and g.dest==20 and g.speed==1.25,"offshore position, heading, clock, destination and speed")
		check(g.weather.snapshot()==c.get_value("world","forge_surface"),"weather state and listener")
		var flow=g.weather.conditions(g.p,g.clock).flow
		check(g.write_save() and g.read_save() and g.weather.conditions(g.p,g.clock).flow==flow,"same wind after second reload")
		check(FileAccess.get_sha256("user://americas-before-forge-1.4.cfg")==hash_before,"original career backup is byte identical")
	g.queue_free();await process_frame
	quit(int(failures>0))
