extends SceneTree
var fails:=0
func check(ok:bool,what:String):
	print("LOCAL ", "PASS " if ok else "FAIL ",what)
	if not ok:fails+=1
func clear(t):
	for s in t.ships:t.refund(s)
	t.ships=[];t.reset_views();t.initial=true;t.delay=0.
func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g);g.new_game(0);g.set_process(false);g.set_physics_process(false)
	var t=g.traffic
	t.dice.seed=57841
	g.seed_weather=5722793;g.weather.reset(g.seed_weather)
	var absent:=[]
	var approaches:=[]
	var cap:=0
	for i in g.atlas.ports.size():
		clear(t)
		t.schedule(.1,g.atlas.ports[i].p,3600.,g.ocean,.1)
		var dock:=false;var incoming:=false
		for s in t.ships:
			dock=dock or (s.a==i and s.phase=="berthed")
			incoming=incoming or (s.b==i and s.phase=="sea")
		if not dock:absent.append(i)
		if not incoming:approaches.append(i)
	check(absent.is_empty(),"initial occupied berth across %d ports, missing %s"%[g.atlas.ports.size(),absent])
	check(approaches.is_empty(),"initial incoming traffic across ports, missing %s"%[approaches])
	clear(t)
	var p:Vector2=g.p
	t.schedule(.1,p,0.,g.ocean,0.)
	var first:int=t.ships[0].uid
	var arrived:={}
	var dep:=false
	for sec in 3600:
		t.schedule(1.,p,sec,g.ocean,.1)
		cap=maxi(cap,t.ships.size())
		for s in t.ships:
			if s.uid==first and s.phase=="sea":dep=true
			if s.phase=="berthed" and s.a==0 and s.uid!=first:arrived[s.uid]=true
	check(dep and arrived.size()>0 and cap<=4,"1 hour stationary Port Royal, %d distinct incoming berthed, original departed %s, peak %d"%[arrived.size(),dep,cap])
	clear(t)
	var s:Dictionary=t.catalog[0].duplicate()
	var lane:Dictionary=t.track(s);t.prepare(s,lane)
	s.uid=t.next_id;t.next_id+=1;s.away=0.;s.distance=0.;s.phase="berthed";s.wait=8.;s.canvas=0.;s.at=t.position_on(s,lane,0.)
	s.bow=(s.at-t.position_on(s,lane,4.)).angle()
	t.cargo(s);t.ships=[s];t.initial=false;t.restore_local(t.snapshot(),p)
	var hull:int=t.visuals[s.uid].get_instance_id()
	var same:=true;var berthed:=-1
	for sec in 9000:
		var observer:Vector2=s.at-Vector2.from_angle(s.bow)*32.
		t.schedule(1.,observer,sec,g.ocean,0.)
		same=same and t.visuals.has(s.uid) and t.visuals[s.uid].get_instance_id()==hull
		if s.a==1 and s.phase=="berthed":berthed=sec;break
	check(same and berthed>0,"followed same hull at 32 m from Port Royal to Passage Fort, berthed at %d seconds"%berthed)
	t.update(98.,s.at+Vector2(2600.,0.),9500.,g.ocean,0.)
	t.update(1.,s.at,9501.,g.ocean,0.)
	t.update(98.,s.at+Vector2(2600.,0.),9599.,g.ocean,0.)
	check(t.visuals.has(s.uid) and t.visuals[s.uid].get_instance_id()==hull and s.away==98.,"return resets grace, two separate 98 second absences")
	var snap:Dictionary=t.snapshot()
	var uid:int=s.uid
	var old_pos:Vector2=s.at
	var count:int=t.ships.size()
	check(g.write_save() and g.read_save(),"round trip of career save")
	s=t.ships[0]
	check(t.ships.size()==count and s.uid==uid and s.at.distance_to(old_pos)<.15 and s.away==98. and t.dice.state==snap.state and absf(t.delay-snap.delay)<.01 and t.next_id==snap.next and t.claims==snap.claims,"identity, position, grace, berth reservations, spawn delay and random stream restored")
	t.update(2.1,s.at+Vector2(2600.,0.),9601.,g.ocean,0.)
	old_pos=s.at
	t.update(5.,s.at,9606.,g.ocean,0.)
	check(not t.visuals.has(uid) and not t.ships.has(s) and s.at==old_pos and not uid in t.claims.values() and not t.wind_cache.has(uid),"retired voyage, model, wind samples and claims after 100 seconds")
	clear(t)
	t.schedule(0.,g.p,0.,g.ocean,0.)
	check(t.ships.is_empty(),"paused spawn clock")
	var hidden:=0;var visible:=0
	var eye:Camera3D=g.eye
	for zoom in [22.,75.]:
		eye.fov=zoom
		for j in 48:
			clear(t)
			eye.global_position=t.to_global(Vector3(p.x,2.,p.y))
			eye.global_rotation=Vector3(0,j*TAU/48.,0)
			if t.seed_ship(p,eye,"sea",false):
				var pt:Vector2=t.ships[0].at
				if eye.is_position_in_frustum(t.to_global(Vector3(pt.x,4.,pt.y))):visible+=1
				else:hidden+=1
	check(hidden>0 and visible==0,"runtime spawns over 96 headings and lens settings, %d off camera, %d in view"%[hidden,visible])
	clear(t)
	var seam:=false
	for leg in t.catalog:
		lane=t.track(leg)
		for raw in lane.points:
			var wrapped:Vector2=g.atlas.world.wrap(raw)
			if wrapped.distance_to(raw)<10.:continue
			if t.seed_ship(wrapped,null,"sea",true):
				var pt:Vector2=g.atlas.world.near_to(t.ships[0].at,wrapped)
				seam=pt.distance_to(wrapped)<=t.SHOW
				if seam:break
		if seam:break
	check(seam,"local query across wrapped world coordinates")
	g.queue_free();await process_frame;quit(int(fails!=0))
