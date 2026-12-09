extends SceneTree
const Shop=preload("res://provisions.gd")
var g
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,detail:String):
	print("PASS " if ok else "FAIL ",detail)
	if not ok:failures+=1

func capture(tag:String):
	var directory:=OS.get_environment("VOYAGE_SHOTS")
	if directory.is_empty():return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory.path_join(tag+".png"))

func run():
	g=load("res://voyage.tscn").instantiate()
	root.add_child(g)
	g.new_game(12,0,2)
	g.muted=true
	g.set_process(false)
	g.set_physics_process(false)
	var e=g.econ
	e.money=500
	g.go_ashore()
	g.foot=g.atlas.service_at(12,"shop")
	g._process(.016)
	g.open_desk("shop")
	preload("res://fishing/gear.gd").purchase(e,12,"ShrimpPieces",2,2)
	g.desk.quantities.water.value=1
	g.desk.quantities.charcoal.value=2
	g.desk.quantities.chest.value=1
	g.desk.quantities.cask.value=1
	check("79.5" in g.desk.bill.text,"After buying 2 bulk bait packs, single water + 2 charcoal + a chest + a full cask = 79.5 silver")
	await capture("provisions-order")
	g.desk.check.pressed.emit()
	check(e.money==368.5 and e.gear.bait==200 and e.packages.size()==2,"Multi-item order debited exactly, two physical items await pickup")
	var snapshot:Dictionary=e.state().duplicate(true)
	Shop.checkout(e,12,false,{"bait":900,"water":5})
	check(snapshot==e.state(),"Rejected purchase leaves entire economy intact")
	var pantry=e.pantry
	var mahi=pantry.add("Mahi-mahi",750,55)
	var grilled=pantry.add("Mahi-mahi",740,53)
	pantry.bag[grilled].cooked=true
	check(pantry.fullness(pantry.bag[mahi])==25 and pantry.fullness(pantry.bag[grilled])==75 and pantry.price(pantry.bag[grilled])==7,"Mahi raw/grilled 25/75 hunger, grilled price 7")
	pantry.add("Atlantic herring",110,22)
	g.desk_cmd("market_tab",true)
	g.desk.quantities["Grilled mahi-mahi"].value=1
	g.desk.quantities["Raw atlantic herring"].value=1
	g.desk.check.pressed.emit()
	check(e.money==377.5 and pantry.bag.size()==1 and pantry.bag.has(mahi),"One sale moves two species/preparations and keeps the unsold raw fish")
	pantry.fuel_seconds=18.
	pantry.stack(0,"Mahi-mahi",1)
	pantry.advance(60.)
	check(pantry.fuel_seconds==0. and pantry.grates[0].elapsed==18.,"Last fuel pauses grill without losing food or progress")
	pantry.refuel()
	pantry.advance(90.)
	check(pantry.grates[0].output.size()==1 and pantry.fuel_seconds==pantry.MEASURE_SECONDS-90.,"One measure completes large fish and continues burning when idle")
	g.resume()
	g.stow.handle()
	var chest_id:String=e.carry_id
	check(chest_id!="" and e.packages[chest_id].equipment=="chest","G at the merchant picks up the first ordered chest")
	if chest_id=="":quit(1);return
	var chest:Dictionary=e.packages[chest_id]
	g.supply_chest.open(chest)
	var layout=e.inventory_slots
	var cells:Array=layout.grid(e)
	layout.transfer(e,{},cells.find_custom(func(s):return s.get("key","")=="bait"),chest,0,38)
	layout.transfer(e,{},cells.find_custom(func(s):return s.get("key","")=="charcoal"),chest,1,1)
	layout.transfer(e,chest,0,{},cells.find_custom(func(s):return s.get("key","")=="bait" and s.n<61),4)
	check(chest.contents.bait==34 and e.gear.bait==166 and chest.contents.charcoal==1,"Chest transfers supplies both ways")
	g.resume()
	g.ashore=false
	g.below=true
	g.helm=false
	g.yaw=0.
	g.pitch=-.72
	g.below_at=Vector2(1.1,2.45)
	g._process(.016)
	g.stow.put_down(chest)
	check(chest.where=="hold","Chest releases at the aimed point in the hold")
	g.ashore=true
	g.below=false
	g.foot=g.atlas.service_at(12,"shop")
	g._process(.016)
	g.stow.handle()
	var cask_id:String=e.carry_id
	if cask_id=="":
		check(false,"Collect second item");quit(1);return
	var cask:Dictionary=e.packages[cask_id]
	e.thirst=10.
	Shop.drink(e,cask)
	check(cask.drinks==99. and e.thirst==47.,"One direct drink consumes one of 100 and restores normal thirst")
	cask["roll"]=PI*.5
	g.stow.update_hand()
	for i in 120:g.stow.step(1./60.)
	check(absf(cask.drinks-91.)<.01,"Two seconds held sideways spill eight drinks")
	cask["roll"]=0.
	g.ashore=false
	g.below=true
	g.below_at=Vector2(-1.1,2.45)
	g._process(.016)
	g.stow.put_down(cask)
	await physics_frame
	g.write_save()
	g.read_save()
	e=g.econ
	check(e.packages[chest_id].contents.bait==34 and absf(e.packages[cask_id].drinks-91.)<.02 and e.pantry.fuel_seconds==pantry.MEASURE_SECONDS-90. and e.money==377.5,"Real save/reload retains chest, spilled water, exact silver, fuel and cooked fish")
	var empty_cask:Dictionary=e.packages[cask_id]
	Shop.spill(empty_cask,0.,40.)
	g.stow.grab(empty_cask)
	g.below=false;g.ashore=false;g.helm=false;g.tied=false
	var offshore:Vector3=g.vessel.to_global(Vector3(8.,2.,0.))
	g.eye.global_transform=Transform3D(Basis.IDENTITY,offshore+Vector3.BACK*g.stow.hand_distance)
	g.stow.put_down(empty_cask)
	check(empty_cask.drinks==0. and empty_cask.where=="water","An empty cask goes over the rail by normal release")
	var ship_at:Vector2=g.p
	g.p=Vector2(offshore.x+g.stow.SIGHT_RANGE+20.,offshore.z)
	g.stow.step(1./60.)
	check(not e.packages.has(cask_id),"Discarded cask retires beyond sight")
	g.p=ship_at
	e.lose_piece(e.packages[chest_id])
	g.stow.sync()
	g.below=true
	g.ashore=false
	g.helm=false
	g.tied=true
	g.heading=0.
	g.yaw=0.
	g.pitch=0.
	var valid:=true
	var placed:=0
	var lb:=0
	var centers:={}
	for n in 28:
		var tools:bool=n>=20
		var id:int=920 if tools else 919
		var lot=e.job(id)
		if lot==null:
			lot={"id":id,"good":"Shipyard tools" if tools else "Sailmaker’s canvas","lb":105 if tools else 85,"qty":8 if tools else 20,"barrels":0,"origin":12,"dest":0,"done":0,"private":false,"staged":0,"hand":0,"aboard":0}
			e.lots.append(lot)
		var box:Dictionary=e.create_piece(lot,n,"staged")
		g.stow.grab(box)
		var column:int=n/3
		var level:int=n%3
		var x:float=-1.24 if column%2==0 else 1.24
		var z:float=2.08-(column/2)*1.09
		var dims:Vector3=g.stow.size_of(box)
		var base:float=centers.get(column,0.)
		var target:=Vector3(x,base+dims.y*.5+.029,z)
		g.eye.global_transform=g.interior.global_transform*Transform3D(Basis.IDENTITY,target+Vector3.BACK*g.stow.hand_distance)
		var msg:String=g.stow.put_down(box)
		if box.where!="hold":
			print("release ",n," ",msg)
			valid=false
			break
		centers[column]=base+dims.y
		lb+=box.lb
		placed+=1
		for frame_index in 8:await physics_frame
	for i in 75:await physics_frame
	g.stow.snapshot()
	var initial:={}
	for uid in g.stow.bodies:initial[uid]=g.stow.bodies[uid].position
	var max_jitter:=0.
	for n in 60:
		await physics_frame
		g.stow.step(1./60.)
		for uid in initial:max_jitter=maxf(max_jitter,initial[uid].distance_to(g.stow.bodies[uid].position))
	check(valid and placed==28 and lb==2540,"Rear-to-front 20 × 85 lb and 8 × 105 lb, through actual held-item release and contacts")
	check(max_jitter<.012,"At berth worst local drift over 60 ticks = %.4f m"%max_jitter)
	check(g.interior.walk_aisle(Vector2.ZERO,Vector2(1.30,0)).x>1.25 and not g.stow.blocks_walk(Vector2.ZERO,Vector2(0,-.15),true),"Walkable clear centre aisle beside loaded stacks")
	var top_count:=0
	for uid in initial:
		if (initial[uid]-g.stow.HOLD_OFFSET).y>1.19:top_count+=1
	check(top_count>=9,"Nine third-level crates remain supported, measured "+str(top_count))
	if not OS.get_environment("VOYAGE_SHOTS").is_empty():
		g.below_at=Vector2(0,3.0)
		g.pitch=-.20;g.yaw=0.;g.passage.hatch_open=true
		g._process(.02)
		g.ui.hud.hide()
		await capture("ketch-cargo")
		g.ui.hud.show()
	g.write_save();g.read_save()
	var error:=0.
	for uid in initial:error=maxf(error,g.stow.bodies[uid].position.distance_to(initial[uid]))
	check(g.stow.bodies.size()==28 and error<.025,"Loaded ketch restores 28 cargo transforms, maximum error %.5f m"%error)
	g.below=false;g.ashore=false;g.helm=false;g.station=""
	for i in g.lookout.ways.size():
		var leg:Array=g.lookout.ways[i]
		g.deck=Vector2(leg[0].x,leg[0].z)
		var boarded:bool=g.lookout.board()
		g.lookout.move(24.,1.)
		check(boarded and g.lookout.progress==1. and g.vessel.to_local(g.lookout.eye()).y>9.,"Reach ketch lookout "+str(i))
		g.lookout.move(24.,-1.)
		check(g.station=="" and g.lookout.chosen==-1,"Descend to the deck "+str(i))
	g.tied=false
	g.speed=3.
	g.stow.last_speed=g.speed
	for rough in [false,true]:
		var drift:=0.
		var fixture:Node3D=g.mount_lamps.mounted.values()[0]
		var bracket:=fixture.transform
		for tick in 180:
			var t:=tick/60.
			g.vessel.rotation.z=(.15 if rough else .012)*sin(t*2.4)
			g.vessel.rotation.x=(.10 if rough else .005)*sin(t*1.6)
			g.vessel.position.x+=.05
			g.stow.step(1./60.)
			await physics_frame
			for uid in initial:drift=maxf(drift,initial[uid].distance_to(g.stow.bodies[uid].position))
		check(drift<.08 and fixture.transform.is_equal_approx(bracket),("Rough" if rough else "Calm")+" underway test · worst cargo shift %.4f m, bracket stays fixed"%drift)
	var sample:={"species":"Mahi-mahi","power":1.48,"random_state":731}
	g.angling.sim.begin(sample)
	sample.tension=30.
	g.angling.sim.advance(sample,1./60.,true,.25)
	check(sample.progress>0.,"Original fishing retrieves immediately at 30% tension")
	g.hud()
	check("1691" not in g.ui.status.text and ":" in g.ui.status.text,"HUD shows local voyage time and calendar day")
	print("VOYAGE TWO FINISHED ",failures)
	g.queue_free();await process_frame;quit(1 if failures else 0)
