extends SceneTree
const MINUTES:=35
func _initialize():call_deferred("run")
func run():
	var game=load("res://voyage.tscn").instantiate();root.add_child(game)
	game.muted=true;game.new_game(10,0,2);game.resume()
	var output:=OS.get_environment("PRA_CAPTURES")
	var start:=Time.get_ticks_msec()
	var last:=start
	var tally:=PackedFloat64Array()
	var minute:=0
	var careers:Array=[]
	var first_career:String=game.profiles.current
	if not game.write_save("manual"):quit(2);return
	var manual:String=game.profiles.files(first_career,"manual-")[0]
	var initial_hash:=FileAccess.get_sha256(manual)
	var auto_verified:=false
	var failed:=false
	var csv:=FileAccess.open(output+"/watch.csv",FileAccess.WRITE)
	csv.store_line("minute,mode,frames,p50_ms,p95_ms,p99_ms,max_ms,static_bytes,objects,orphans,local_ships")
	while Time.get_ticks_msec()-start<MINUTES*60000:
		await process_frame
		var now:=Time.get_ticks_msec()
		tally.append(now-last);last=now
		var elapsed:=now-start
		if not auto_verified and elapsed>=1795000:
			var autosaves:Array=game.profiles.files(first_career,"auto-")
			if not autosaves.is_empty():
				auto_verified=FileAccess.get_sha256(manual)==initial_hash and game.read_save(autosaves[0]) and game.profiles.current==first_career
				print("REALTIME elapsed_ms=",elapsed," autosaves=",autosaves.size()," manual and reload=",auto_verified)
				if not auto_verified:failed=true;break
				game.resume()
		if minute%7==1:game.yaw=fposmod(elapsed*.00025,TAU)
		if minute%7==2 and int(elapsed/1500)%2==0:
			if game.page!="chart":game.chart()
			game.ui.chart.zoom=.003*pow(1.45,int(elapsed/350)%14);game.ui.chart.refresh_live()
		elif minute%7==2 and game.page=="chart":game.resume()
		if elapsed<(minute+1)*60000:continue
		tally.sort()
		csv.store_line("%d,%d,%d,%.2f,%.2f,%.2f,%.2f,%d,%d,%d,%d"%[minute+1,minute%7,tally.size(),tally[tally.size()/2],tally[int(tally.size()*.95)],tally[int(tally.size()*.99)],tally[-1],OS.get_static_memory_usage(),Performance.get_monitor(Performance.OBJECT_COUNT),Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),game.traffic.ships.size()])
		csv.flush();tally.clear();minute+=1
		match minute%7:
			1:
				game.helm=false;game.ashore=false
				game.apply_walk(Vector2(.04,0.),.016)
			2:game.helm=true;game.chart()
			3:
				game.resume()
				game.tied=false;game.ashore=false;game.anchored=false
				game.sail=.60;game.speed=2.;game.p=game.atlas.at(game.last_port,Vector2(450.,0.))
			4:
				if not game.write_save("manual"):failed=true
				else:careers.append(game.profiles.current.path_join("resume.cfg"))
			5:
				if auto_verified and not careers.is_empty() and not game.read_save(careers[0]):failed=true
				game.resume()
			6:
				if auto_verified:
					game.menu_cmd("title");game.new_game(0,0,2)
				else:
					game.last_port=[0,10,18,65,91][int(minute/7)%5]
					game.tied=true;game.snap_berth()
				game.resume()
			0:
				game.ocean.stream_at(game.p)
				if not game.write_save("manual") or (auto_verified and not game.read_save()):failed=true
	failed=failed or not auto_verified
	print("WATCH elapsed_ms=",Time.get_ticks_msec()-start," minutes=",minute," saves=",careers.size()," failures=",int(failed))
	game.free();await process_frame;quit(int(failed))
