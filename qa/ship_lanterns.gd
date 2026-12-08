extends SceneTree
var failed:=0
func check(ok:bool,what:String):
	print("PASS " if ok else "FAIL ",what)
	if not ok:failed+=1
func _initialize():call_deferred("run")
func press(g,code:Key):
	var event:=InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=true
	g._input(event)
func click(g,button:MouseButton):
	var event:=InputEventMouseButton.new();event.button_index=button;event.pressed=true
	g._input(event)
func look(g,from:Vector3,at:Vector3):
	g.eye.global_position=g.vessel.to_global(from)
	g.eye.look_at(g.vessel.to_global(at),Vector3.UP)
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g);g.new_game(0,0,2)
	g.set_process(false);g.set_physics_process(false);g.helm=false;g.muted=true
	var mounts=g.mount_lamps
	check(mounts.mounted.size()==1 and g.ship_lamps.lights.is_empty(),"Ketch supplied with a single removable stern lantern")
	g.econ.gear.erase("ketch_lantern_received");g.econ.gear.erase("lamps");g.econ.gear.wax=67.;g.econ.gear.lit=true
	g.write_save();g.read_save()
	check(g.econ.gear.lamps.size()==1 and g.econ.gear.lamps[0].wax==67. and g.econ.gear.lamps[0].lit,"Legacy ketch save preserves the lit partial candle on its new bracket")
	var before:int=g.econ.money
	g.open_desk("shop")
	g.desk.quantities.lantern.value=1
	g.desk.check.pressed.emit()
	check(g.econ.money==before-6 and g.econ.gear.lamps.size()==2,"Provisions sells one filled lantern for 6 silver")
	g.resume()
	g.econ.money=5;g.econ.trade_gear("lantern")
	check(g.econ.money==5 and g.econ.gear.lamps.size()==2,"Insufficient funds leave inventory and money intact")
	var inv=g.inventory
	var pantry=g.econ.pantry
	var first=pantry.add("Mahi-mahi",700,53)
	pantry.add("Mahi-mahi",850,60)
	var cooked=pantry.add("Mahi-mahi",750,57)
	pantry.bag[cooked].cooked=true
	g.open_inventory()
	var rows:Array=g.econ.inventory_slots.grid(g.econ)
	var raw:int=rows.find_custom(func(s):return s.get("key","")=="raw/Mahi-mahi")
	var cooked_slot:int=rows.find_custom(func(s):return s.get("key","")=="grill/Mahi-mahi")
	check(rows[raw].n==2 and rows[cooked_slot].n==1,"species stacks separate preparation states")
	g.inventory.click_slot(false,raw);g.inventory.qty.value=1;g.inventory.click_slot(false,18)
	check(rows[18].ids==[first] and rows[raw].n==1,"transferred one fish to the hotbar")
	inv.click_slot(false,rows.find_custom(func(s):return s.get("key","")=="lamp/1"));inv.hang.pressed.emit()
	check(g.page=="" and mounts.selected==1,"Inventory opens shipboard placement")
	look(g,Vector3(0,2.15,5.7),Vector3(1.7,2.15,5.7))
	mounts.update(0.)
	check(mounts.proposal.is_empty(),"Occupied aft bracket cannot receive a second lamp")
	for z in [5.7,5.6,5.8,5.45,5.3]:
		for height in [2.08,2.14,2.23,2.30,1.96]:
			look(g,Vector3(-.25,2.62,z),Vector3(-g.stow.half_width(z),height,z))
			mounts.update(0.)
			if not mounts.proposal.is_empty() and mounts.proposal.anchor.x<-.9:break
		if not mounts.proposal.is_empty() and mounts.proposal.anchor.x<-.9:break
	check(not mounts.proposal.is_empty() and mounts.preview.visible,"Live preview reaches opposite rail on real ketch geometry")
	click(g,MOUSE_BUTTON_LEFT)
	check(mounts.mounted.has(1) and g.econ.gear.lamps[1].hull==2 and mounts.selected==-1,"Click hangs second lantern on the chosen rail")
	if mounts.mounted.has(1):
		var wick:Vector3=mounts.mounted[1].lights[0].global_position
		g.eye.look_at(wick,Vector3.UP);press(g,KEY_L)
		g.sea_work.step(288.)
		check(absf(g.econ.gear.lamps[0].wax-66.)<.002 and absf(g.econ.gear.lamps[1].wax-99.)<.002,"Both lit candles burn independently")
		g.write_save();g.read_save()
		check(mounts.mounted.size()==2 and g.econ.gear.lamps[1].lit,"Reload preserves both placements, candle levels and flames")
		look(g,Vector3(0,3.,5.7),g.vessel.to_local(mounts.mounted[1].lights[0].global_position))
		press(g,KEY_F)
		check(g.econ.gear.lamps[1].hull==-1 and not g.econ.gear.lamps[1].lit and mounts.mounted.size()==1,"Take down returns same partially used lantern to inventory")
		mounts.begin(1);click(g,MOUSE_BUTTON_RIGHT)
		check(mounts.selected==-1 and g.econ.gear.lamps[1].hull==-1,"Cancelled placement leaves lantern in bag")
	var working:=0
	for hull in 7:
		g.econ.pack_lanterns();g.econ.hull=hull;g.build_ship()
		g.helm=false;g.ashore=false;g.deck=g.helm_position();g._process(.01)
		if not mounts.begin(1):continue
		var origin:=Vector3(g.deck.x,g.deck_y()+1.58,g.deck.y)
		for dir in [Vector3(.15,-1,.15),Vector3(.45,-1,.25),Vector3(-.15,-1,-.35),Vector3(.7,-.5,-.5),Vector3(-.65,-.5,-.45)]:
			look(g,origin,origin+dir);mounts.update(0.)
			if not mounts.proposal.is_empty():working+=1;break
		mounts.cancel()
	check(working==7,"At least one actual timber accepts a fitting on %d/7 hulls"%working)
	g.econ.hull=2;g.build_ship();g.below=true;g.interior.show();g.eye.cull_mask=3;g.helm=false
	g.eye.global_position=g.interior.to_global(Vector3(0,.8,2.))
	g.eye.look_at(g.interior.to_global(Vector3(.4,-.4,2.5)),Vector3.UP)
	mounts.begin(1);mounts.update(0.)
	check(mounts.proposal.get("inside",false),"Lantern can be hung below deck")
	if mounts.proposal.get("inside",false):
		click(g,MOUSE_BUTTON_LEFT)
		check(mounts.mounted[1].get_parent()==g.interior,"Hold fitting follows the interior visibility and transform")
	g.queue_free();await process_frame;quit(1 if failed else 0)
