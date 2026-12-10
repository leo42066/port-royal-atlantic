extends SceneTree
const Gear=preload("res://fishing/gear.gd")
const Cast=preload("res://fishing/casting.gd")
var g
var a
var e
var failures:=0
var muted_music:=AudioStreamGenerator.new()
var inspect:=OS.get_environment("INSPECT")
func _initialize():call_deferred("run")

func check(ok:bool,label:String):
	print("ANGLER13 ", "PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

func photo(title:String):
	if inspect.is_empty():return
	for j in 3:await process_frame
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg(inspect+title+".jpg",.94)
	print("SHOT ",title)

func tap(code:Key):
	for down in [true,false]:
		var ev:=InputEventKey.new();ev.keycode=code;ev.physical_keycode=code;ev.pressed=down
		root.push_input(ev,true)

func mouse(down:bool,button:=1,pt:=Vector2.ZERO):
	var ev:=InputEventMouseButton.new();ev.button_index=button;ev.pressed=down
	ev.position=pt;ev.global_position=pt;root.push_input(ev,true)

func button(key:String)->Button:
	for b in root.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and (b.name==key or b.text.get_slice("\n",0)==key or b.accessibility_name==key):return b
	return null

func press(key:String):
	for i in 3:await process_frame
	var b:=button(key)
	if not b or b.disabled:
		check(false,"No usable button "+key+" on "+g.page);return
	var p:=b.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new();motion.position=p;motion.global_position=p
	root.push_input(motion,true)
	mouse(true,1,p);mouse(false,1,p)
	for i in 2:await process_frame

func look(yaw:float,pitch:float):
	var ev:=InputEventMouseMotion.new()
	ev.relative=Vector2(angle_difference(g.yaw,yaw)/.0024,(g.pitch-pitch)/.0022)
	root.push_input(ev,true)
	g.history_valid=false;g._process(.016);g.hud()

func tick(n:int,dt:=1./60.):
	for j in n:
		g.clock+=dt;g.ui.tick(dt)
		a.step(dt)
	a.draw(g.clock)

func cast_to(feet:float,heading:float,photo_name:="")->float:
	var at_start:float=g.heading
	var rod:Dictionary=a.hand()
	var wind_test:=photo_name=="wind"
	var tried:=""
	for angle in [0.,.08,-.08,.17,-.17,.28,-.28,.45,-.45]:
		look(heading+angle,.055)
		mouse(true)
		if a.charging<0.:check(false,"Mouse press did not begin a cast");return -1.
		for frame in 194:
			a.step(1./60.);g.ui.tick(1./60.)
			var prediction:=Cast.solve(g,rod,a.charging)
			if wind_test:
				if frame==137:break
			elif prediction.length*Gear.FT>=feet or a.charging>=Cast.CHARGE:break
		a.draw(g.clock);g.hud()
		if not wind_test and not photo_name.is_empty() and angle==0.:await photo(photo_name)
		mouse(false)
		if a.busy():break
		tried+=" "+str(g.ui.toast.text)
	if not a.busy():
		check(false,"No launch at %.1f ft on hull %d%s"%[feet,e.hull,tried]);return -1.
	var r:Dictionary=rod.cast
	var target:Vector2=r.float_at
	var length:float=r.length*Gear.FT
	var ship_velocity:Vector2=r.flight.boat
	var travel:float=r.flight.time
	if g.tied:check(g.tied and travel>0.,"Cast from docked ketch at Port Morant")
	if feet==100.:
		check(g.write_save() and g.read_save(),"Reload during a cast")
		e=g.econ;a=g.angling;r=a.hand().cast
		check(r.get("flight",{}).get("target",Vector2.INF).distance_to(target)<.12 and r.phase=="cast","Airborne target preserved by save")
		g.history_valid=false;g._process(.016);g.wind_speed=0.
	var frame_time:=1./60.
	tick(1)
	if not wind_test and not photo_name.is_empty():
		tick(floori(travel*15.))
		await photo("flight")
	var n:=0
	while r.get("phase","")=="cast" and n<480:
		if not g.tied and not g.anchored and g.speed>0.:
			g.advance_boat(g.p+ship_velocity*frame_time,at_start)
			g.vessel.global_position+=Vector3(ship_velocity.x,0.,ship_velocity.y)*frame_time
			g.eye.global_position+=Vector3(ship_velocity.x,0.,ship_velocity.y)*frame_time
		a.step(frame_time);g.ui.tick(frame_time);g.clock+=frame_time;n+=1
	a.draw(g.clock)
	var impact:Vector3=a.tackle.splash_at+g.chart_origin
	var ok:bool=r.get("phase","")=="waiting" and target.distance_to(Vector2(impact.x,impact.z))<.11 and a.water(target)
	check(ok,"Hull %d   target %.0f ft   cast %.1f ft   %.2f s   splash on target   bearing %.0f°"%[e.hull,feet,length,travel,rad_to_deg(g.yaw+g.heading)])
	return length

func wind_in():
	if not a.busy():return
	mouse(true)
	for i in 5200:
		if not a.busy():break
		a.step(1./60.)
	mouse(false);a.draw(g.clock)
	check(not a.busy(),"Clear the line with the retrieve control")

func equipment():
	g.open_desk("shop")
	await press("Fishing Shop")
	await press("Bait")
	await press("Whole shrimp")
	var bill:=Gear.quote(e,g.last_port,"WholeShrimp",1)
	var before:float=e.money
	await photo("bait-shop")
	await press("Purchase")
	check(Gear.count(e,"WholeShrimp")==bill.total and e.money==before-bill.cost,"Selected whole shrimp and paid the displayed pack price")
	await press("Hooks")
	await press("Medium float hook")
	await press("Purchase")
	check(Gear.count(e,"FloatHook")==1,"Purchased medium float hook")
	if g.page=="tackle":tap(KEY_ESCAPE)
	if g.page=="desk":tap(KEY_ESCAPE)
	if g.page=="":tap(KEY_ESCAPE)
	await press("Fishing Equipment")
	check(g.page=="tackle" and g.outfitter.tile_buttons.size()==8,"Pause menu opens all eight fitting tiles")
	await press("Slot_bait");await press("Choice_WholeShrimp")
	await press("Slot_hook")
	var wrong:=button("Choice_SeaHook")
	check(wrong and wrong.disabled,"Heavier hook disabled with load warning")
	await photo("hook-picker")
	await press("Choice_FloatHook")
	var s:Dictionary=a.bag.rods[0]
	check(s.hook=="FloatHook" and s.bait=="WholeShrimp" and Gear.count(e,"SmallHook")==1 and Gear.count(e,"FloatHook")==0,"Direct swap returns exactly one old hook")
	await press("Setup5");await press("Setup1")
	await photo("equipment")
	if g.page=="tackle":tap(KEY_ESCAPE)
	if g.page=="":tap(KEY_ESCAPE)
	await press("Settings");await press("Gameplay")
	var prior:int=g.ocean.surface_weather.probability
	# Native acceptance, ZIP verification and re-download share one runner profile.
	# Exercise both states on every pass even if the previous process left hints off.
	if not a.guided():await press("Fishing tutorial")
	check(a.guided(),"Tutorial enabled through settings")
	await press("Fishing tutorial");await photo("guidance")
	check(not a.guided() and prior==g.ocean.surface_weather.probability,"Guidance switched off independently of weather")
	tap(KEY_ESCAPE);tap(KEY_ESCAPE)
	check(g.page=="","Resume from Settings")
	check(g.write_save() and g.read_save(),"Reload configured career")
	e=g.econ;a=g.angling;g.helm=false
	check(a.bag.rods.size()==5 and a.bag.rods[0].hook=="FloatHook" and a.bag.rods[0].bait=="WholeShrimp","All setups and selected hook and bait persist")

func fish():
	tap(KEY_TAB);tap(KEY_1)
	look(PI*.5,.05)
	var stock:=Gear.count(e,"WholeShrimp")
	mouse(true);tick(33);mouse(true,2);mouse(false,2);mouse(false)
	check(not a.busy() and a.charging<0. and Gear.count(e,"WholeShrimp")==stock and not a.watch.visible,"Cancel without consuming bait or showing the float")
	var ft:float=await cast_to(36.,PI*.5,"charge")
	if ft<0.:return
	var r:Dictionary=a.hand().cast
	check(Gear.count(e,"WholeShrimp")==stock-1 and a.watch.visible and "ft" in a.length_label.text,"One portion consumed and float instrument live")
	await photo("float")
	var view=a.views[0]
	var knob:Vector3=view.joint(view.parts.rod,"Knob")
	var start:Vector3=view.hands.right.global_position
	var distance:float=r.length
	mouse(true);tick(10);mouse(false)
	var delta:Vector3=view.joint(view.parts.rod,"Knob")-knob
	check(delta.length()>.002 and (view.hands.right.global_position-start).distance_to(delta)<.001 and r.progress>0.,"Crank, handle and hand move together while winding")
	check(r.float_at.distance_to(r.base)<distance and view.cord.get_surface_count()==1,"Line contracts with the retrieve")
	for j in 5000:
		if r.get("phase","")!="waiting":break
		a.step(.25);g.ui.tick(.25);g.clock+=.25
	if r.get("phase","")!="nibble":
		check(false,"No natural bite after waiting");return
	tick(2)
	check(a.watch.visible and is_equal_approx(a.watch.tilt,view.parts.float.rotation.z),"Nibble indicator tracks float tilt")
	while r.phase=="nibble":tick(1)
	tick(18)
	check(a.watch.dip>.18 and a.watch.dip==view.float_dip and a.cue.text=="Bite!","Submerged bite with tutorial off")
	await photo("bite")
	mouse(true,2);mouse(false,2);tick(1)
	check(r.get("phase")=="fight" and not a.watch.visible and not g.ui.catch_card.visible,"Right-click strike, no centre instructions")
	await photo("fight")
	for j in 7200:
		if r.get("phase","")!="fight":break
		if a.pulling!=(r.tension<59.):mouse(not a.pulling)
		a.step(1./60.);g.clock+=1./60.
		if j%9==0:a.draw(g.clock)
	mouse(false)
	if r.get("phase","")!="landing":check(false,"Unable to bring fish to hand");return
	tick(90)
	var fish_model=view.parts.fish
	var mouth:Vector3=view.joint(fish_model,"HookPoint")
	var tail:Vector3=view.joint(fish_model,"Peduncle")
	check(mouth.y>tail.y and mouth.distance_to(view.joint(view.parts.hook,"BaitPin"))<.002,"Hook at jaw and tail below mouth for "+r.species)
	await photo("landing")
	tick(40);tap(KEY_TAB);tick(1)
	check(e.pantry.bag.size()==1 and not a.panel.visible and not a.watch.visible and not a.catch_icon.visible,"Landed one fish and cleared fishing indicators")
	if e.pantry.bag.size()==1:
		var item:Dictionary=e.pantry.bag.values().front()
		var id:String=Gear.D.data.species[item.species].id
		check(g.galley.food_art(item.species,false,true)==Gear.icon(id,false,true) and g.galley.food_art(item.species,true,true)==Gear.icon(id,true,true),"Grill selects matching raw and cooked art")

func distances():
	if a.busy():check(false,"Line still deployed");return
	if not a.mode:tap(KEY_TAB)
	tap(KEY_2)
	g.tied=false;g.anchored=true;g.speed=0.;g.wind_speed=0.
	g.p=g.atlas.at(g.last_port,Vector2(1600.,0.))
	g.deck=Vector2(1.48,1.);g.helm=false
	for feet in [10.,50.,100.,150.,200.]:
		var ft:float=await cast_to(feet,PI*.5,"long-power" if feet==200. else "")
		check(absf(ft-feet)<3.5,"Power meter within 3.5 ft of %.0f ft   actual %.1f ft"%[feet,ft])
		wind_in()
	g.wind_speed=8.
	look(1.57,.055)
	g.from=g.heading+g.yaw
	var against:=Cast.solve(g,a.hand(),2.3)
	var a_ft:float=await cast_to(against.length*Gear.FT,1.57,"wind")
	wind_in()
	g.from+=PI
	var following:=Cast.solve(g,a.hand(),2.3)
	var b_ft:float=await cast_to(following.length*Gear.FT,1.57,"wind")
	wind_in()
	check(a_ft>0. and b_ft>a_ft+1.,"Equal charge   headwind %.1f ft   tailwind %.1f ft"%[a_ft,b_ft])
	g.wind_speed=2.;g.anchored=false;g.speed=2.2
	for hull in 7:
		e.hull=hull;g.build_ship();g.helm=false;g.below=false;g.ashore=false
		var side:=1. if hull%2==0 else -1.
		g.deck=Vector2(side*g.stow.half_width(1.)*.73,1.)
		var start:Vector2=g.p
		var result:float=await cast_to(65.,side*PI*.5)
		check(result>0. and g.p.distance_to(start)>1.,"Underway on "+a.Rail.HULL[hull])
		wind_in()
	tap(KEY_3)
	var normal:float=await cast_to(46.,PI*.5)
	check(normal>0. and not a.watch.visible,"Bottom rig hides float instrument")
	wind_in()
	tap(KEY_TAB)

func run():
	if not inspect.is_empty():RenderingServer.render_loop_enabled=false
	if not OS.get_environment("PRA_GEAR_PACK").is_empty():muted_music.take_over_path("res://music/echoes.res")
	g=load("res://voyage.tscn").instantiate()
	root.add_child(g);g.voyage_music.engaged=true
	var port:int=g.atlas.ports.find_custom(func(p):return p.name=="Port Morant")
	g.new_game(port,0,2);g.set_process(false);g.set_physics_process(false);g.muted=true
	a=g.angling;e=g.econ;g.helm=false;g.deck=Vector2(1.5,1.);g.clock=4500.;e.money=1500.
	e.gear.pole=true;e.gear.bait=200;e.gear.erase("angler");a.saved_equipment()
	Gear.adjust(e,"SeaHook",1)
	var sea:=Gear.setup("OffshoreRod",true);sea.starter=false;sea.bait="WholeSquid";sea.line="TarredSeaSpool";sea.hook="OffshoreHook"
	Gear.adjust(e,sea.bait,48);a.bag.rods.append(sea)
	var bottom:=sea.duplicate(true);bottom.method=1;bottom.leader="BottomLeader";bottom.float="";bottom.sinker="PyramidSinker"
	a.bag.rods.append(bottom);a.bag.rods.append(Gear.setup("HeavySeaRod"));a.bag.rods.append(Gear.setup("MediumRod"))
	look(1.57,.055)
	await equipment()
	e.dice.seed=1691;g.speed=0.;g.wind_speed=1.
	await fish()
	await distances()
	if g.page=="" and not a.guided():
		tap(KEY_ESCAPE);await press("Settings");await press("Gameplay");await press("Fishing tutorial")
		check(a.guided(),"Re-enabled guidance for the next playthrough")
	print("ANGLER13 failures=",failures)
	g.free();await process_frame;quit(int(failures>0))
