extends SceneTree
var failed:=false
func check(ok:bool, description:String):
	print("PASS " if ok else "FAIL ",description)
	failed=failed or not ok
func _initialize():run.call_deferred()
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.new_game(0,0,0);g.set_process(false);g.set_physics_process(false)
	var t=g.traffic
	t.reset_views()
	var s={"a":0,"b":1,"type":0,"s":0.,"pilot":2,"n":0}
	var lane:Dictionary=t.track(s);t.prepare(s,lane)
	s.distance=0.;s.phase="berthed";s.wait=8.;s.canvas=0.;s.at=t.position_on(s,lane,0.)
	s.bow=(s.at-t.position_on(s,lane,4.)).angle()
	s.uid=0;s.away=0.
	t.ships=[s];t.restore_local(t.snapshot(),g.p)
	var identity:=0;var same:=true;var arrival:=-1;var shallow:=-INF
	for sec in 12000:
		var eye:Vector2=s.at-Vector2.from_angle(s.bow)*32.
		t.update(1.,eye,sec,g.ocean,0.)
		if identity==0:identity=t.visuals[0].get_instance_id()
		if t.visuals[0].get_instance_id()!=identity:same=false
		shallow=maxf(shallow,g.atlas.height_at(s.at))
		if s.a==1 and s.phase=="berthed":arrival=sec;break
	check(same and arrival>10 and shallow<-.45,"Port Royal to Passage Fort, followed at 32 m, same hull throughout, arrival %d s, shallowest %.2f m"%[arrival,shallow])
	var observer:Vector2=s.at+Vector2(2500,0)
	t.update(98.,observer,12100.,g.ocean,0.)
	t.update(1.,s.at,12101.,g.ocean,0.)
	t.update(98.,s.at+Vector2(2500,0),12200.,g.ocean,0.)
	check(t.visuals.has(0) and t.visuals[0].get_instance_id()==identity,"98 s outside, return, 98 s outside retains instance")
	t.update(4.,s.at+Vector2(2500,0),12204.,g.ocean,0.)
	var prior:Vector2=s.at
	check(not t.visuals.has(0),"model released after grace")
	t.update(35.,s.at+Vector2(4000,0),12239.,g.ocean,0.)
	t.update(.1,s.at,12240.,g.ocean,0.)
	check(not t.visuals.has(0) and t.ships.is_empty() and s.at==prior,"retired merchant no longer simulated")
	t.initial=true;t.delay=0.;t.schedule(.1,g.p,12241.,g.ocean,0.)
	s=t.ships[0]
	prior=s.at
	var phase:String=s.phase
	check(g.write_save() and g.read_save() and prior.distance_to(t.ships[0].at)<.2 and t.ships[0].phase==phase,"voyage position and phase saved and reloaded")
	var b=g.econ
	g.ashore=false;g.tied=false;g.anchored=false
	var curve:=Curve2D.new()
	curve.bake_interval=32.
	for pt in g.atlas.route(0,15):curve.add_point(pt)
	var total:=0;var deep:=0;var low:=99;var high:=0;var middle:=0
	for i in 64:
		b.flotsam.seed=512+i;b.sea_time=0.;b.drift.clear()
		b.next_drift=b.Salvage.interval(b.flotsam)*b.flotsam.randf_range(.15,1.)
		var n:=0
		for sec in range(0,28800,20):
			var travel:=sec*2.15
			g.p=curve.sample_baked(fmod(travel,curve.get_baked_length()))
			var diff:Vector2=curve.sample_baked(fmod(travel+1.,curve.get_baked_length()))-g.p
			g.heading=atan2(diff.x,-diff.y);g.closest=g.atlas.nearest(g.p);g.speed=2.15
			g.sea_work.step(20.)
			if not b.drift.is_empty() and b.drift.age==0.:
				n+=1
				if g.p.distance_to(g.atlas.ports[g.closest].p)>3000.:deep+=1
		total+=n;low=mini(low,n);high=maxi(high,n)
		if n>=8 and n<=10:middle+=1
	check(total/64.>=8. and total/64.<=10. and low<high and deep>total*.5,"64 eight-hour replays mean %.3f range %d..%d, %d/64 in band, %d/%d >3 km from ports"%[total/64.,low,high,middle,deep,total])
	var bins:={};var silver:=0;var rare:=0;var coins:={}
	for j in 200000:
		var item:Dictionary=b.Salvage.reward(b.flotsam)
		bins[item.item]=bins.get(item.item,0)+1
		if item.item=="silver":
			silver+=1;coins[item.amount]=coins.get(item.amount,0)+1
			if item.amount>=90:rare+=1
	print("REWARDS ",bins," 90+ ",rare," 100 ",coins.get(100))
	check(bins.size()==5 and coins.size()==100 and silver<21000 and rare<300 and coins[10]>coins[50] and coins[50]>coins[100],"all loot groups and integer payouts, steep silver tail")
	b.drift={"at":g.p,"age":5.,"item":"silver","amount":100}
	var next:float=b.next_drift;var state:int=b.flotsam.state
	check(g.write_save() and g.read_save() and g.econ.flotsam.state==state and g.econ.drift.amount==100 and absf(next-g.econ.next_drift)<.1,"save preserves sealed loot, random state and schedule")
	b=g.econ
	var box:Dictionary=b.take_drift_cask();var cash:int=b.money
	b.open_drift_cask(box);b.open_drift_cask(box)
	check(b.money==cash+100,"two open attempts pay once")
	var lamp=load("res://weather/lanterns.gd").new();root.add_child(lamp);lamp.candle_fixture(Vector3.ZERO)
	lamp.illumination(1.,0.);check(not lamp.fires[0].visible and lamp.lights[0].light_energy==0.,"daylight unlit")
	lamp.illumination(-.02,0.);check(lamp.fires[0].visible and lamp.lights[0].light_energy>0.,"dusk lit")
	var dark:=1.;var bright:=0.;var fixed:Transform3D=lamp.fires[0].transform
	for j in 600:
		lamp.illumination(-1.,j/60.)
		dark=minf(dark,lamp.lights[0].light_energy);bright=maxf(bright,lamp.lights[0].light_energy)
	check(dark>.51 and bright-dark>.12 and fixed==lamp.fires[0].transform,"flame flicker %.3f..%.3f and fixed wick"%[dark,bright])
	for jump in [false,true]:
		var m=load("res://environment/whale_motion.gd").new()
		var n=load("res://environment/humpback.tscn").instantiate();g.ocean.add_child(n);m.bind(n,jump)
		var tip:=-10.;var impact:=0.
		for j in 1980:
			var clock:=j/60.
			n.position.z=-m.travel(clock)
			m.update(n,clock,0.,g.ocean,clock,.25)
			tip=maxf(tip,m.tip_height);impact=maxf(impact,m.magnitude)
		check(impact>=(1. if jump else .5) and (jump or tip>1.) and m.tip_height<0.,"breach %s peak tip %.2f m impact %.2f final tip %.2f m"%[jump,tip,impact,m.tip_height])
	lamp.queue_free();g.queue_free();await process_frame;quit(int(failed))
