extends SceneTree
# Sample a chart-following passage every 30 simulated seconds. Counts represent
# distinct ships near the route with no sampled land barrier, not human sightings.
var failed:=0
func check(ok:bool,what:String):
	print("PASS " if ok else "FAIL ",what)
	if not ok:failed+=1

func _initialize():call_deferred("run")

func run():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g)
	g.set_process(false);g.set_physics_process(false)
	g.new_game(0,0,2)
	var traffic=g.traffic
	traffic.dice.seed=57841
	g.seed_weather=5722793;g.weather.reset(g.seed_weather)
	var path:=Curve2D.new()
	for leg in [[0,2],[2,5],[5,12]]:
		for point in g.atlas.route(leg[0],leg[1]):
			if path.point_count==0 or path.get_point_position(path.point_count-1)!=point:path.add_point(point)
	var duration:=int(8.5*3600.)
	var close_ships:={}
	var ships_in_range:={}
	var dark:=false
	var daylight:=false
	var eye:Camera3D=g.eye if OS.get_environment("USE_LOOKOUT")=="1" else null
	var peak:=0
	for secs in range(0,duration+1,30):
		var at:=path.sample_baked(path.get_baked_length()*float(secs)/duration)
		g.weather.advance(30.,secs)
		if eye:
			var front:=path.sample_baked(path.get_baked_length()*float(secs)/duration+10.)-at
			eye.global_position=traffic.to_global(Vector3(at.x,3.,at.y))
			if front.length()>.01:eye.look_at(eye.global_position+Vector3(front.x,0,front.y))
		traffic.schedule(30.,at,secs,g.ocean,0.,eye)
		peak=maxi(peak,traffic.ships.size())
		for i in traffic.visuals:
			var ship=traffic.visuals[i]
			var point:=Vector2(ship.position.x,ship.position.z)
			var light=ship.get_node("SternLight")
			var sun:float=g.weather.sky(point,secs).sun.y
			if sun<-.1 and light.get_node("DistantWick").visible and light.lights[0].visible:dark=true
			if sun>.1 and not light.get_node("DistantWick").visible and not light.lights[0].visible:daylight=true
			# Exclude harbor clustering. Sample the approximate eye-to-mast sightline.
			if g.atlas.ports[g.atlas.nearest(at)].p.distance_to(at)<1200.:continue
			var seen:=true
			for j in range(1,12):
				var f:=float(j)/12.
				if g.atlas.height_at(at.lerp(point,f))>lerpf(2.8,9.,f):seen=false;break
			if seen and at.distance_to(point)<=1050.:
				ships_in_range[i]=true
				if at.distance_to(point)<350.:close_ships[i]=true
		if secs%300==0:await process_frame
	check(peak<=4,"peak active %d, lookout %s"%[peak,eye!=null])
	check(close_ships.size()>1,"%d distinct ships within 350 m offshore; %d within 1,050 m along Port Royal–Port Morant–Petit-Goave–Jamestown"%[close_ships.size(),ships_in_range.size()])
	check(dark and daylight,"AI ship stern candles and distant glow respond to local night and daylight")
	g.queue_free();await process_frame;quit(1 if failed else 0)
