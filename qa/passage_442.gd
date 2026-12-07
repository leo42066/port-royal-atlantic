extends SceneTree
const Market=preload("res://provisions.gd")
var fails:=0
func check(ok:bool,msg:String):
	if not ok:fails+=1
	print("PASS " if ok else "FAIL ",msg)
func _initialize():call_deferred("test")
func mouse(b:int,down:bool):
	var e:=InputEventMouseButton.new();e.button_index=b;e.pressed=down;return e
func test():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g);g.new_game(11,0,0)
	g.set_process(false);g.set_physics_process(false);g.muted=true;g.tied=false;g.ashore=false;g.helm=true
	g.p=Vector2(-5800,-32600)
	var paths:=0;var dry:=0
	for id in g.atlas.ports.size():
		g.set_dest(id)
		if g.route_points.size()>1 and g.route_points[0]==g.p and g.atlas.world.wrap(g.route_points[-1]).distance_to(g.atlas.ports[id].p)<.12:paths+=1
		for j in range(1,g.route_points.size()):
			if not g.atlas.world.small_clear(g.route_points[j-1],g.route_points[j],g.atlas):dry+=1
	check(paths==g.atlas.ports.size() and dry==0,"All destinations from underway · paths %d / dry legs %d"%[paths,dry])
	g.set_dest(10)
	var range0:float=g.remaining_nm
	var leg1:Vector2=g.route_points[1]
	g.p=g.p.move_toward(leg1,100.)
	g.refresh_distance()
	check(absf((range0-g.remaining_nm)*1852.-100.)<.03,"100 m traveled on first leg equals 0.054 nm off remaining route")
	var pos:Vector2=g.p
	var bearing:float=g.pilot_bearing
	var remaining:float=g.remaining_nm
	g.write_save();g.set_dest(0);g.p=Vector2.ZERO;g.read_save();g.refresh_distance()
	print("restore delta ",g.p.distance_to(pos)," bearing ",g.pilot_bearing-bearing," nm ",g.remaining_nm-remaining)
	check(g.p.distance_to(pos)<.01 and g.dest==10 and g.ui.chart.track[0]==g.p and absf(g.remaining_nm-remaining)<.02,"Underway resume preserves vessel, destination and plotted distance")
	var book=g.econ
	book.make_board(11)
	var old:Dictionary=book.offers_by_port[11].duplicate(true)
	for n in 10:g.write_save();g.read_save();g.econ.make_board(11)
	check(old==g.econ.offers_by_port[11],"All board fields unchanged after ten reloads")
	book=g.econ;book.now=old.expires+.1;book.make_board(11)
	check(old!=book.offers_by_port[11],"Board renews after economic expiry")
	var p=book.pantry
	var test_p=load("res://galley/pantry.gd").new()
	test_p.fuel_seconds=.6*test_p.BURN_SECONDS
	for n in 11:test_p.add("Chub mackerel",350)
	test_p.stack(0,"Chub mackerel",11);test_p.advance(480.);test_p.collect(0,true,8);test_p.advance(180.)
	check(test_p.bag.size()==8 and test_p.grates[0].output.size()==3 and test_p.fuel_seconds==2220.,"Single grate · 11 fish · 37 minutes left after collecting first eight")
	p.select_hull(6)
	p.fuel_seconds=.60*p.BURN_SECONDS
	for n in 11:p.add("Chub mackerel",350)
	for j in 4:p.stack(j,"Chub mackerel",3)
	p.advance(180.)
	var done:=0
	for slot in p.grates:done+=slot.output.size()
	check(done==11 and p.fuel_seconds==.60*p.BURN_SECONDS-180.,"11 medium fish across four grates use three minutes")
	var left:float=p.fuel_seconds
	p.advance(21.);g.write_save();g.read_save()
	p=g.econ.pantry
	check(p.lit and absf(p.fuel_seconds-left+21.)<.001,"Burning with empty input · exact countdown after resume")
	p.advance(p.BURN_SECONDS);check(not p.lit and p.fuel_seconds==0,"Extinguishes at zero")
	book=g.econ
	book.money=20.;Market.checkout(book,11,false,{"hook":1});Market.checkout(book,11,false,{"hook":1})
	check(book.gear.hook and book.money==12.,"Rope hook purchased once")
	g.p=Vector2(-3800,-31700);g.helm=false;g.tied=false;g.ashore=false;g.station="";g.speed=2.;g._process(.016)
	var h=g.sea_work.hook
	var k:=InputEventKey.new();k.keycode=KEY_K;k.pressed=true
	g._input(k)
	check(h.equipped,"Equip on foot aboard")
	g._input(mouse(1,true));g._input(mouse(2,true))
	check(not h.equipped and h.mode=="hand","Cancel during throw")
	g._input(k)
	var hand:Vector3=h.hand()
	book.drift={"at":Vector2(hand.x+14.,hand.z-3.),"amount":4,"item":"bait","age":6.}
	g.eye.look_at(h.barrel()-g.chart_origin)
	g._input(mouse(1,true))
	var catch_at:=-1
	for j in 480:
		g.eye.global_position+=Vector3.FORWARD*(2./60.)
		g.p+=Vector2.UP*(2./60.);g.clock+=1./60.
		g.sea_work.step(1./60.)
		if h.mode=="caught" and catch_at<0:
			catch_at=j;g._input(mouse(1,false));g._input(mouse(1,true))
		if book.carry_id!="":break
	check(catch_at>=0 and book.carry_id!="" and book.drift.is_empty(),"Hook catches a cask 14 m abeam under way and hauls it into hands at 2 m/s")
	if book.carry_id!="":
		var bait:int=book.gear.bait
		g.write_save();g.read_save();book=g.econ
		var box:Dictionary=book.packages[book.carry_id]
		book.open_drift_cask(box)
		check(book.gear.bait==bait+4 and book.drift.is_empty(),"Recovered cargo yields saved reward after reload")
	# Long route replay at a prescribed track speed. Use actual chart, ocean, weather,
	# fuel and encounter updates. All seconds belong to this isolated test career.
	g.p=g.atlas.ports[5].p;g.set_dest(12)
	var curve:=Curve2D.new()
	for v in g.route_points:curve.add_point(v)
	var duration:=30600.;var speed:=curve.get_baked_length()/duration
	book=g.econ;book.flotsam.seed=442;book.next_drift=1200.;book.sea_time=0.;book.drift.clear()
	book.pantry.fuel_seconds=book.pantry.BURN_SECONDS;book.pantry.ignite()
	var encounters:=0
	var worst:=0.
	var longest:=0.
	var tiles_min:=99999
	var tiles_max:=0
	for secs in range(0,30601,10):
		var at:=curve.sample_baked(secs*speed)
		var delta:Vector2=at-g.p
		if delta.length()>0.:g.heading=atan2(delta.x,-delta.y)
		g.p=at;g.speed=speed;g.clock=secs;g.closest=g.atlas.nearest(at)
		g.refresh_distance()
		worst=maxf(worst,g.p.distance_to(g.ui.chart.track[0]))
		var pending:bool=book.drift.is_empty()
		g.sea_work.step(10.);book.pantry.advance(10.)
		if pending and not book.drift.is_empty():encounters+=1
		if secs%600==0:
			g.ocean.coast.stream_near(at)
			tiles_min=mini(tiles_min,g.ocean.coast.batches.size());tiles_max=maxi(tiles_max,g.ocean.coast.batches.size())
			await process_frame
	print("TRIP 8.5h speed ",speed*1.94384," kn. barrels ",encounters," chart max error ",worst," end nm ",g.remaining_nm," coast groups ",tiles_min,"-",tiles_max)
	check(worst==0. and encounters>1 and encounters<35 and g.remaining_nm<.035 and not book.pantry.lit,"Extended route replay")
	g.queue_free();await process_frame;quit(int(fails>0))
