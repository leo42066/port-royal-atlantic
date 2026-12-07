extends SceneTree
const Stores=preload("res://career/stores.gd")
const Market=preload("res://provisions.gd")
const Journal=preload("res://career/ledger.gd")
var failures:=0
func check(ok:bool,item:String):
	print("CAREER7 ", "PASS " if ok else "FAIL ",item)
	if not ok:failures+=1
func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.set_physics_process(false);g.set_process(false)
	g.new_game(10,0,3);g.muted=true
	var e=g.econ
	var a=g.atlas
	var start:float=e.money
	for dest in [0,1]:
		var bid:Dictionary=e.board[0]
		bid.qty=28;bid.lb=85;bid.good="Sailmakers’ canvas";bid.dest=dest;bid.barrels=0;bid.service=true;bid.bonus=0;bid.fee=280+dest*28
		e.accept(0)
	for box in e.packages.values():
		e.move_piece(box,"hold")
		var k:int=box.serial;box.at=Vector3((k%4-1.5)*.68,.45+floori(k/20.)*.58,((k/4)%7-3)*1.15)
	g.stow.sync()
	check(g.write_save("manual") and g.read_save(),"56 packages saved and reloaded")
	e=g.econ
	var counts:=[0,0]
	for box in e.packages.values().duplicate():
		var lot:Dictionary=e.job(box.lot)
		var port:int=lot.dest
		check(str(a.ports[port].name) in e.freight_label(box) and ("#"+str(lot.id)) in e.freight_label(box) and box.lb==85,"contract and destination on "+box.uid)
		e.move_piece(box,"hand")
		var before=e.money
		e.deliver(box,1-port)
		if box.where!="hand" or before!=e.money:failures+=1
		e.deliver(box,port);counts[port]+=1
	check(counts==[28,28] and e.packages.is_empty() and e.lots.is_empty() and e.money==start+588.,"correct warehouses and exact 588 silver for 56 identical packages")
	g.stow.sync();e.money=40000
	var boston:=Journal.yard_index(a,"Boston");var japan:=Journal.yard_index(a,"Nagasaki")
	g.last_port=boston;g.tied=true;g.snap_berth()
	g.open_desk("yard");g.desk_cmd("book_page","catalog");g.desk_cmd("catalog_hull",2);g.desk_cmd("catalog_yard",japan)
	g.desk_cmd("order_import",[2,japan]);var q:Dictionary=e.gear.get("ship_order",{})
	check(not q.is_empty() and q.arrival>g.clock and q.fee>0,"Boston import from Nagasaki")
	check(Journal.collect(g).begins_with("Your ship"),"no early delivery")
	g.clock=q.arrival+.1;g.last_port=0;Journal.pulse(g)
	check(q.announced and Journal.collect(g).begins_with("Your ship"),"delivery announced away from receiving yard")
	g.last_port=boston;g.snap_berth()
	g.desk_cmd("collect_import",0);check(e.builder=="Nagasaki" and e.hull==2 and not e.gear.has("ship_order"),"collection and trade-in once in Boston")
	var receipt:=Market.checkout(e,boston,false,{"salter":1,"chest":2,"mallet":1,"coat":1,"salt":5})
	check(receipt.begins_with("Purchased"),"all cold gear and both chests purchased")
	var boxes:Array=e.packages.values().filter(func(box):return box.get("equipment")=="chest")
	var barrel:Dictionary=e.packages.values().filter(func(box):return box.get("equipment")=="salter")[0]
	var fish_id:String=e.pantry.add("Atlantic bluefin tuna",4000,55.)
	e.pantry.bag[fish_id].merge({"origin_zone":"Temperate Atlantic","catch_lat":42.,"catch_lon":-65.})
	e.pantry.advance(3600.*6.)
	var fresh:float=e.pantry.remaining(e.pantry.bag[fish_id])
	g.desk.salting=barrel;g.open_desk("salter");g.desk_cmd("brine",["Atlantic bluefin tuna",false])
	check(barrel.uses==Stores.TRIAL.data.salt_uses-1 and barrel.cured.has(fish_id) and absf(e.pantry.remaining(barrel.cured[fish_id])-fresh)<.001,"salt one fish, use one salt and barrel use, preserve age")
	g.desk_cmd("brine",["Atlantic bluefin tuna",true])
	var home:=preload("res://career/fisheries.gd").quote(e.pantry.bag[fish_id],a.ports[boston],15)
	var export_price:=preload("res://career/fisheries.gd").quote(e.pantry.bag[fish_id],a.ports[japan],15)
	check(export_price>home,"regional export price")
	var c=g.supply_chest
	e.water=165
	var before:=Stores.carried(e)
	c.open(boxes[0]);c.transfer("water",150)
	check(e.water==165 and Stores.chest(e,boxes[0])==0.,"overcapacity transfer preserves both containers")
	c.transfer("water",100);check(e.water==65 and absf(Stores.carried(e)+Stores.chest(e,boxes[0])-before)<.01,"chest mass counted once")
	c.open(boxes[1]);c.transfer("water",55)
	c.transfer("meal/"+e.pantry.title(e.pantry.bag[fish_id]),1)
	check(boxes[1].contents.meals.has(fish_id) and absf(e.pantry.remaining(boxes[1].contents.meals[fish_id])-fresh)<.001,"preserved fish in separate chest")
	g.resume();g.helm=false;g.tied=false;g.ashore=false;g.below=false
	g.deck=Vector2.ZERO
	var lamp:Dictionary=e.new_lantern()
	lamp.merge({"hull":e.hull,"anchor":Vector3(3.,2.,0.)},true)
	e.gear.lamps.append(lamp)
	g.stow.list_angle=0.;g.stow.step(1.)
	var starboard:float=g.stow.list_angle
	lamp.anchor.x=-3.;g.stow.list_angle=0.;g.stow.step(1.)
	check(g.stow.list_angle>starboard,"mounted lantern mass follows its port or starboard attachment")
	e.gear.lamps.erase(lamp)
	g.preferences.section="HUD"
	var physical:float=Stores.carried(e)
	for units in ["Metric","Freedom Units"]:
		g.preferences.change("Weight Units",units);g.write_hud()
		var written:=ConfigFile.new();var metric:bool=units=="Metric"
		check(written.load(g.preferences.PATH)==OK and written.get_value("preferences","Weight Units")==units and
				(g.Weight.grams(1000.).contains("kg") if metric else g.Weight.grams(1000.).contains("lb")) and
				g.ui.status.text.contains("°C" if metric else "°F") and Stores.carried(e)==physical,"weight, temperature and settings persistence in "+units)
	var cold:={"temperature_c":-6.}
	e.gear.coat_worn=false;g.frost.exposure=0.;g.frost.tick(600.,cold)
	var exposed:float=g.frost.exposure
	e.gear.coat_worn=true;g.frost.exposure=0.;g.frost.tick(600.,cold)
	check(exposed>0. and g.frost.exposure<exposed,"wearing the coat reduces cold exposure")
	g.frost.advance(3600.,{"temperature_c":-9.,"precipitation":1.},Vector2(1.,0.),.65)
	g.stow.step(.1)
	var kg:float=g.frost.mass_kg;var moment:Vector3=g.frost.moment;var draft:float=g.stow.draft_change
	check(kg>1. and moment.x>0. and moment.y>0. and draft>0.,"windward ice mass, raised center of gravity and draft")
	g.frost.equip()
	var patch:Dictionary=g.frost.patches[0];var local:Vector3=patch.at
	g.eye.global_position=g.frost.to_global(local+Vector3(0,.95,.2));g.eye.look_at(g.frost.to_global(local))
	var other:float=g.frost.patches[-1].kg
	var lost:float=g.frost.strike()
	check(lost>0. and is_equal_approx(g.frost.mass_kg,kg-lost) and g.frost.patches[-1].kg==other,"aimed mallet removes only local ice")
	var held:float=g.frost.mass_kg
	g.write_save("manual");check(g.read_save() and absf(g.frost.mass_kg-held)<.03,"ice save/load")
	e=g.econ
	check(e.packages[barrel.uid].uses==Stores.TRIAL.data.salt_uses-1 and e.packages[boxes[1].uid].contents.meals.has(fish_id) and e.gear.mallet,"physical equipment save/load")
	g.frost.advance(3600.*24.,{"temperature_c":14.},Vector2.ZERO,0.);g.stow.step(.1)
	check(g.frost.mass_kg<held and g.stow.draft_change<draft,"natural melting and displacement recovery")
	g.Ledger.depart(g);g.last_p=g.p;g.p+=Vector2(5000.,100.);g.Ledger.movement(g);g.clock+=3600.;g.last_port=0;g.Ledger.arrive(g)
	check(e.gear.voyages[-1].m>5000. and e.gear.voyages[-1].end>e.gear.voyages[-1].start,"voyage log records time and actual distance")
	g.Ledger.awards(g);var awarded:Dictionary=e.gear.achievements.duplicate();var purse:float=e.money;g.Ledger.awards(g)
	check(awarded==e.gear.achievements and purse==e.money,"award idempotence")
	g.tied=false;g.ashore=false;g.speed=0.;g.last_port=boston
	var coast:Vector2=a.ports[boston].p
	var located:=false
	for r in range(10,400,4):
		for i in 24:
			var candidate:=coast+Vector2.from_angle(TAU*i/24.)*r
			if a.height_at(candidate)>-.55 and a.height_at(candidate)<1.3:
				g.p=candidate
				if Journal.rescue(g,false).begins_with("Move"):located=true;break
		if located:break
	var grounded:Vector2=g.p;var silver:float=e.money;var cargo:Dictionary=e.packages.duplicate(true)
	var result:=Journal.rescue(g,true)
	check(located and result.begins_with("Hull recovered") and Journal.clear_water(g,g.p) and grounded.distance_to(g.p)<=80.05 and silver-e.money==Stores.TRIAL.data.recovery_fee and cargo==e.packages,"paid local grounding recovery preserves cargo")
	check(not Journal.rescue(g,false).begins_with("Move"),"cannot recover repeatedly in open water")
	var pops=preload("res://career/fisheries.gd")
	check(pops.region(47.45,-87.5)=="Great Lakes" and pops.region(42.2,-65.)=="Temperate Atlantic" and pops.region(65.,-168.)=="North Pacific","freshwater, North Atlantic and Bering populations")
	print("CAREER7 failures=",failures)
	g.free();await process_frame;quit(int(failures>0))
