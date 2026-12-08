extends SceneTree
var g
var failed:=0
func _initialize():call_deferred("run")
func check(ok:bool,title:String):
	print("PASS " if ok else "FAIL ",title)
	if not ok:failed+=1
func event(code:int,mouse:bool,down:bool):
	if mouse:
		var m:=InputEventMouseButton.new();m.button_index=code as MouseButton;m.pressed=down;Input.parse_input_event(m)
	else:
		var e:=InputEventKey.new();e.keycode=code as Key;e.physical_keycode=code as Key;e.pressed=down;Input.parse_input_event(e)
	Input.flush_buffered_events()
func tap(code:int,mouse:=false):
	event(code,mouse,true);event(code,mouse,false)
func aim() -> bool:
	for i in 16:
		g.yaw=TAU*float(i)/16.;g.pitch=-.22;g._process(.02)
		if g.angling.cast_point().is_finite():return true
	return false
func stepper(seconds:float):
	for i in ceili(seconds*60.):
		g.clock+=1./60.;g.angling.step(1./60.)
func hook():
	var time:=0.
	while g.econ.rod.get("phase","") in ["cast","waiting"] and time<80.:
		stepper(.25);time+=.25
func test_cast(label_text:String) -> bool:
	if not g.angling.equipped:tap(KEY_B)
	var wet:=aim()
	var previous:int=g.econ.gear.bait
	tap(MOUSE_BUTTON_LEFT,true)
	var good:bool=wet and g.econ.rod.get("phase","")=="cast" and g.econ.gear.bait==previous-1
	check(good,label_text)
	return good
func run():
	g=load("res://voyage.tscn").instantiate();root.add_child(g);g.new_game(1,0,0);g.muted=true
	await physics_frame;await physics_frame
	g.go_ashore();g.foot=g.atlas.service_at(1,"shop");tap(KEY_F)
	g.desk.quantities.pole.value=1
	g.desk.quantities.bait.value=4
	g.desk.check.pressed.emit()
	check(g.econ.gear.pole and g.econ.gear.bait==4,"Provisions sells working pole and bait")
	tap(KEY_ESCAPE);tap(KEY_B);check(not g.angling.equipped and g.econ.gear.bait==4,"shop interior blocks casting without losing bait")
	g.foot=g.Harbor.PIER;g._process(.02);tap(KEY_I);g.inventory.activate(g.econ.inventory_slots.grid(g.econ).find_custom(func(s):return s.get("key","")=="pole"))
	check(g.angling.equipped and g.page=="","inventory equips the pole into first-person view")
	g.pitch=1.2;g._process(.02);tap(MOUSE_BUTTON_LEFT,true)
	check(g.econ.rod.is_empty() and g.econ.gear.bait==4,"cast toward sky refused before bait is spent")
	if test_cast("Passage Fort dock, auto-bait on valid water"):
		stepper(.75);g._process(.02)
		check(g.angling.tackle.cork.visible and absf(g.angling.tackle.wave_y-g.ocean.wave(g.econ.rod.float_at,g.clock,g.storm))<.001,"float follows the live wave")
		tap(MOUSE_BUTTON_RIGHT,true)
		check(g.econ.rod.is_empty() and g.econ.gear.bait==4 and not g.angling.equipped and not g.angling.tackle.cork.visible,"cancel before bite returns bait and clears tackle")
	var harbor=g.ocean.harbors[1]
	var shore:=false
	var wharf:=false
	for y in range(-48,49,4):
		var v:=Vector2(-float(harbor.plan.L)-2.85,y)
		if not harbor.on_pier(v) and harbor.on_apron(v) and harbor.accessible(v):
			g.foot=v
			if aim():wharf=true;break
	if wharf and test_cast("cast from masonry wharf"):tap(MOUSE_BUTTON_RIGHT,true)
	else:check(false,"find accessible masonry wharf with open water")
	for y in range(56,131,2):
		for x in range(-90,12,2):
			var v:=Vector2(x,y)
			if harbor.accessible(v) and not harbor.on_pier(v) and not harbor.on_apron(v) and not is_finite(harbor.walkway_height(v)) and harbor.ground(v)<1.4:
				g.foot=v
				if aim():shore=true;break
		if shore:break
	if shore and test_cast("cast from natural shoreline"):tap(MOUSE_BUTTON_RIGHT,true)
	else:check(false,"find walkable beach on chart")
	g.foot=g.passage.pier_end-Vector2(.12,0);g.yaw=PI*.5;g._process(.02)
	event(KEY_W,false,true)
	for i in 360:
		g.walk(1./60.)
		if not g.ashore:break
	event(KEY_W,false,false)
	check(not g.helm and not g.ashore and g.tied,"walk aboard at Passage Fort")
	g.deck=g.helm_position();tap(KEY_E);tap(KEY_F);g.anchored=true
	if test_cast("cast from anchored sloop"):
		hook();g._process(.02)
		check(g.econ.rod.get("phase","")=="fight" and g.angling.panel.visible,"waiting naturally produces bite and both in-world HUD gauges")
		g.write_save();g.read_save()
		check(g.angling.equipped and g.econ.rod.get("phase","")=="fight","continue resumes hooked fish")
		var fight:Dictionary=g.econ.rod
		fight.tension=30.;fight.progress=25.;fight.age=5.;fight.pulse=.01
		fight.power=1.48;fight.pattern="warning";fight.run_out=true
		fight.species="Mahi-mahi";fight.force=0.;fight.goal_force=0.;fight.stamina=1.;fight.stroke=0.;fight.remainder=0.
		var seeded:=RandomNumberGenerator.new();seeded.seed=24;fight.random_state=seeded.state
		event(MOUSE_BUTTON_LEFT,true,true)
		var advancing:=true
		for n in 900:
			var before:float=fight.progress
			stepper(1./60.)
			advancing=advancing and fight.progress>before
			if fight.tension>=70.:break
		event(MOUSE_BUTTON_LEFT,true,false)
		g._process(.016)
		print("Mouse test tension ",fight.tension," displayed ",g.angling.distance_label.text)
		check(fight.tension>=70. and advancing and g.angling.distance_bar.value>25.,"held mouse advances the in-game retrieval gauge from 30 to 70 tension")
		g.read_save()
		var held:=false
		for i in 3000:
			if g.econ.rod.get("phase","")!="fight":break
			var t:float=g.econ.rod.tension
			if not held and t<52.:held=true;event(MOUSE_BUTTON_LEFT,true,true)
			elif held and t>=71.:held=false;event(MOUSE_BUTTON_LEFT,true,false)
			stepper(1./60.)
		event(MOUSE_BUTTON_LEFT,true,false);stepper(1.5)
		check(g.econ.pantry.bag.size()==1 and g.econ.rod.is_empty(),"pull and release lands exactly one fish into inventory")
		g.write_save();g.read_save();stepper(.5)
		check(g.econ.pantry.bag.size()==1 and g.econ.gear.bait==3,"continued career cannot award the catch twice")
	g.anchored=false;g.storm=.85;g.clock=20000.;g.start_weather(g.ocean.surface_weather.WET)
	g.speed=.85;g.helm=false;g.deck=g.helm_position()
	if test_cast("fish from drifting open deck in wet weather at night"):
		var base:Vector2=g.econ.rod.float_at;var depth_ok:=true
		for i in 45:
			g.p+=Vector2(.006,0);g.clock+=.06;g._process(.06);g.angling.step(.06)
			depth_ok=depth_ok and g.angling.water(g.econ.rod.float_at)
		check(depth_ok and g.econ.rod.world_ship==g.p and base.is_finite(),"moving hull, float and live ocean remain coherent")
		hook();stepper(35.);check(g.econ.rod.is_empty() and g.econ.gear.bait==2,"excessive slack lets fish escape and spends one bait")
	if test_cast("restart after escape"):
		hook();event(MOUSE_BUTTON_LEFT,true,true);stepper(24.);event(MOUSE_BUTTON_LEFT,true,false)
		check(g.econ.rod.is_empty() and g.econ.gear.bait==1,"continuous pull breaks the line before retrieval")
	if test_cast("restart after line break"):
		hook();tap(MOUSE_BUTTON_RIGHT,true)
		check(g.econ.rod.is_empty() and g.econ.gear.bait==0 and not g.angling.panel.visible,"cancel after a bite closes fight and spends bait once")
	tap(KEY_B);tap(MOUSE_BUTTON_LEFT,true);check(g.econ.rod.is_empty() and g.econ.gear.bait==0,"no negative bait")
	g.menu("settings");g.menu_cmd("fish_keys");g.angling.keys.listen(g.angling.keys.EQUIP);tap(KEY_N)
	check(InputMap.action_get_events(g.angling.keys.EQUIP)[0].physical_keycode==KEY_N,"fishing controls remap through settings")
	var sim=g.angling.sim;var results:=[]
	for fps in [30,60,144]:
		var r:Dictionary={"power":1.1,"random_state":78910};sim.begin(r)
		for i in fps*3:sim.advance(r,1./fps,i<fps,.4)
		results.append(Vector2(r.progress,r.tension))
	check(results[0].distance_to(results[1])<.001 and results[1].distance_to(results[2])<.001,"identical three-second input gives same tension and retrieval at 30/60/144 FPS")
	print("ANGLING FINISHED ",failed)
	g.queue_free();await process_frame;quit(1 if failed else 0)
