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
	check(traffic.ships.size()==traffic.LANES.size()+traffic.ATLANTIC.size()+traffic.EXTRA.size()+traffic.AMERICAS.size(),"All scheduled sailings present")
	var snapshot:Array=traffic.ships.duplicate(true)
	traffic.ships.resize(traffic.LANES.size())
	traffic.complete_fleet()
	check(traffic.ships.size()==snapshot.size() and traffic.ships[0]==snapshot[0],"Existing fleets retain original voyages and gain missing sailings")
	traffic.ships=snapshot
	var path:=Curve2D.new()
	for leg in [[0,2],[2,5],[5,12]]:
		for point in g.atlas.route(leg[0],leg[1]):
			if path.point_count==0 or path.get_point_position(path.point_count-1)!=point:path.add_point(point)
	var duration:=int(8.5*3600.)
	var close_ships:={}
	var ships_in_range:={}
	var dark:=false
	var daylight:=false
	for secs in range(0,duration+1,30):
		var at:=path.sample_baked(path.get_baked_length()*float(secs)/duration)
		g.weather.advance(30.,secs)
		traffic.update(30.,at,secs,g.ocean,0.)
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
			if seen:
				ships_in_range[i]=true
				if at.distance_to(point)<350.:close_ships[i]=true
		if secs%300==0:await process_frame
	check(close_ships.size()>1,"%d distinct ships within 350 m offshore; %d within 1,050 m along Port Royal–Port Morant–Petit-Goave–Jamestown"%[close_ships.size(),ships_in_range.size()])
	check(dark and daylight,"AI ship stern candles and distant glow respond to local night and daylight")
	g.queue_free();await process_frame;quit(1 if failed else 0)
