extends SceneTree
const Slots=preload("res://inventory/slots.gd")
const Market=preload("res://provisions.gd")
const Catalog=preload("res://fishing/catalog.gd")
const Fish=preload("res://career/fisheries.gd")
var failures:=0
var checks:=0
func _initialize():call_deferred("run")
func check(value:bool,label:String):
	checks+=1
	print("INVENTORY ", "PASS " if value else "FAIL ",label)
	if not value:failures+=1
func chest(uid:String)->Dictionary:
	return {"uid":uid,"lot":-1,"serial":999,"equipment":"chest","port":0,"where":"pickup","kind":"Chest","lb":32,"contents":{}}
func slot_for(rows:Array,key:String)->int:
	return rows.find_custom(func(s):return s.get("key","")==key)
func stock(e,key:String)->int:
	var n:=Slots.amount(e,{},key)
	for b in e.packages.values():
		if b.get("equipment","")=="chest":n+=Slots.amount(e,b,key)
	return n
func origins(e)->Dictionary:
	var result:={}
	var stores:Array=[e.pantry.bag]
	for b in e.packages.values():
		if b.get("equipment","")=="chest":stores.append(b.contents.get("meals",{}))
	for store in stores:
		for id in store:
			if result.has(id):check(false,"duplicate fish record "+str(id))
			result[id]=store[id].get("origin_zone","")
	return result
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.new_game(0,0,0);g.set_physics_process(false);g.set_process(false)
	var e=g.econ;var inv=e.inventory_slots
	check(str(ProjectSettings.get_setting("application/config/version"))=="0.6.4-playtest.9.2-forge.1.8.0","packaged game identifies Playtest 9.2")
	e.food=0;e.water=0;e.gear.bait=65
	g.open_inventory()
	var rows:Array=inv.grid(e)
	check(g.inventory.personal_buttons.size()==19 and Slots.PERSONAL==10 and Slots.HOTBAR==9 and g.inventory.hud_cells.size()==9,"10 personal and nine separate numbered hotbar slots")
	check(rows[0].n==64 and rows[1].n==1,"fills a compatible stack to 64 then starts a new slot")
	g.inventory.click_slot(false,0);g.inventory.qty.value=7;g.inventory.click_slot(false,10)
	check(rows[0].n==57 and rows[10].n==7,"UI splits seven into the first hotbar slot")
	g.inventory.click_slot(false,10);g.inventory.click_slot(false,0)
	check(rows[0].n==64 and rows[10].is_empty(),"UI merges hotbar stack into the bag")
	var a:=chest("test-A");var b:=chest("test-B");e.packages[a.uid]=a;e.packages[b.uid]=b
	g.supply_chest.open(a)
	check(g.inventory.chest_buttons.size()==27 and g.inventory.chest_buttons[0].get_parent().columns==9,"physical chest displays three rows of nine")
	g.inventory.click_slot(false,0);g.inventory.qty.value=20;g.inventory.click_slot(true,26)
	g.supply_chest.open(b)
	check(a.contents.bait==20 and inv.grid(e,b)[26].is_empty() and e.gear.bait==45,"different chests on one ship retain independent contents")
	var lamp:Dictionary=e.new_lantern();lamp.wax=37.;e.gear.lamps.append(lamp)
	var li:int=e.gear.lamps.size()-1;var lk:="lamp/"+str(li)
	check(inv.transfer(e,{},slot_for(inv.grid(e),lk),b,0,1) and lamp.chest==b.uid and lamp.wax==37.,"unique lantern keeps identity and condition in chest")
	var ids:=[]
	for i in 66:
		var id:String=e.pantry.add("Atlantic cod",100+i*7)
		e.pantry.bag[id].origin_zone="Northern Atlantic" if i%2 else "Baltic";ids.append(id)
	var cooked:String=e.pantry.add("Atlantic cod",400);e.pantry.bag[cooked].cooked=true
	var other:String=e.pantry.add("Pacific cod",600)
	var ix:=slot_for(inv.grid(e),"raw/Atlantic cod");var raw:Dictionary=inv.grid(e)[ix]
	check(raw.n==64 and slot_for(rows,"grill/Atlantic cod")>=0 and slot_for(rows,"raw/Pacific cod")>=0,"species and preparation form separate 64-fish stacks regardless of weight")
	var before:=origins(e)
	check(inv.transfer(e,{},ix,a,1,19) and inv.transfer(e,a,1,{},12,11) and origins(e)==before,"origin records survive splitting and moving through a chest and hotbar")
	check(e.pantry.stack(0,"Atlantic cod",1)==1 and e.pantry.grates[0].input.size()==1,"one raw cod loaded onto grill")
	var meal:Dictionary=e.pantry.grates[0].input[0];var gid:String=meal.id;var zone:String=meal.origin_zone
	var fuel:float=e.pantry.fuel_seconds;var sec:float=e.pantry.duration(meal);var kg:int=e.gear.charcoal
	e.pantry.advance(sec+.01);var gridout:Array=e.pantry.grates[0].output
	check(gridout.size()==1 and gridout[0].id==gid and gridout[0].species=="Atlantic cod" and gridout[0].cooked and gridout[0].origin_zone==zone,"grill converts exactly the same fish and preserves its catch origin")
	check(absf(fuel-e.pantry.fuel_seconds-sec-.01)<.01 and e.gear.charcoal==kg,"one cook advances fuel only by elapsed time")
	e.pantry.collect(0,true,1)
	var base={"Ballyhoo":1,"Lane snapper":3,"Bar jack":4,"Atlantic chub mackerel":2,"Atlantic mackerel":3,"Atlantic herring":1,"Scup":2,"Black sea bass":4,"Mahi-mahi":5,"Pacific herring":1,"European anchovy":1,"Yellow perch":3,"Flying fish":3,"Channel catfish":4,"Lake trout":4,"Walleye":4,"Pacific cod":4,"Atlantic cod":4,"Atlantic bluefin tuna":5,"Pacific bluefin tuna":5,"Yellowfin tuna":5}
	var correct:=true;var art:=true;var residents:={}
	for name in base:
		for done in [false,true]:
			var item={"species":name,"cooked":done}
			correct=correct and e.pantry.price(item)==base[name]+(2 if done else 0) and e.pantry.fullness(item)==base[name]*(15 if done else 5)
			var tex=g.inventory.meal_icon(name,done);art=art and tex!=null and tex.get_width()==(439 if name=="Ballyhoo" else 377)
	for z in ["Great Lakes","St. Lawrence","Mississippi","North Pacific","Mediterranean","Northern Atlantic","Temperate Atlantic","Baltic","Tropical Pacific","Indian Ocean","South Pacific","Southern Atlantic","Tropical Atlantic"]:
		for offshore in [false,true]:
			for k in Fish.population(z,20.,offshore,7):
				if Fish.population(z,20.,offshore,7)[k]>0:residents[k]=true
	check(correct and base.size()==21,"all historic and approved prices and raw/grilled hunger values")
	check(art,"all 42 raw and grilled inventory graphics resolve with the original artwork widths")
	check(residents.size()==21 and Catalog.ORIGINAL.size()==21,"all 21 species have positive native fishery weights")
	var m=Market.rows(e,false,0)
	check(not m.has("salt") and not m.has("salter") and not e.pantry.has_method("remaining") and not e.pantry.data().has("locker"),"no personal salt, salter, food clock or ship locker")
	var legacy:Dictionary=e.state().duplicate(true);legacy.erase("inventory_slots")
	legacy.seafaring.gear.salt=3;legacy.seafaring.gear.bait=1400
	legacy.seafaring.pantry.locker={"9000":{"id":"9000","species":"Lake trout","grams":700,"cm":30.,"salted":true,"fresh_since":-15000.,"cooked":false,"origin_zone":"Great Lakes"}}
	legacy.seafaring.pantry.next=9100
	var salter:=chest("old-salter");salter.equipment="salter";salter.uses=47;salter.cured={"9001":{"id":"9001","species":"Yellow perch","grams":300,"cm":10.,"salted":true,"cooked":false,"origin_zone":"Mississippi"}}
	legacy.seafaring.packages[salter.uid]=salter;legacy.seafaring.packages[a.uid].contents.water=1900
	legacy.seafaring.packages[b.uid].contents.salt=2
	var cash:float=e.money;e.restore(legacy)
	check(e.money==cash+5 and not e.gear.has("salt") and e.packages[salter.uid].equipment=="chest","refund exactly the purchased salt and convert the barrel in place")
	check(origins(e).get("9000")=="Great Lakes" and origins(e).get("9001")=="Mississippi" and not e.packages[salter.uid].contents.meals["9001"].has("salted"),"old locker, aged and cured fish recover as raw with origins intact")
	check(stock(e,"bait")==1420 and stock(e,"water")==1900 and inv.recovery_count>0,"oversized bag and chest migrate to physical pickup chests without loss")
	var snap:Dictionary=e.state().duplicate(true);e.restore(snap)
	check(e.money==cash+5 and stock(e,"bait")==1420 and stock(e,"water")==1900 and e.packages.size()==snap.seafaring.packages.size(),"repeat save/load neither duplicates items nor refunds twice")
	check(g.write_save("manual") and g.read_save() and stock(e,"water")==1900,"on-disk career round trip preserves provision counts")
	e.pantry.bag.clear();e.gear=e.INITIAL_GEAR.duplicate(true);e.gear.bait=19*64;e.water=0;e.food=0;inv.personal=[]
	var silver_before:float=e.money
	check(not inv.accepts(e,{"water":1}) and Market.checkout(e,0,false,{"water":1}).contains("full") and e.money==silver_before and e.water==0,"full inventory rejects purchase atomically")
	e.drift={"item":"water","amount":3}
	var cask:Dictionary=e.take_drift_cask()
	check(e.open_drift_cask(cask).contains("sealed") and e.packages.has(cask.uid) and e.water==0,"full inventory leaves salvage physically sealed")
	e.gear.bait-=64
	check(e.open_drift_cask(cask).contains("3 drinks") and e.water==3 and not e.packages.has(cask.uid),"salvage can be reopened exactly once after making room")
	e.gear.bait+=64;e.water=0
	e.rod={"species":"Mahi-mahi","grams":650,"cm":42.,"phase":"landed","origin_zone":"Tropical Atlantic"}
	check(not e.land_fish(e.rod,true) and e.rod.get("species")=="Mahi-mahi","full inventory keeps the landed fish on the line")
	e.gear.bait-=64
	check(e.land_fish(e.rod,true) and e.rod.is_empty() and not e.land_fish(e.rod,true),"make room and collect held fish exactly once")
	g.ashore=false;g.helm=false;g.station="";g.below=false;g.deck=Vector2.ZERO
	var start:Vector2=g.deck
	e.gear.bait=0;g.apply_walk(Vector2(.2,0),.1);var empty_step:Vector2=g.deck-start
	g.deck=start;e.gear.bait=19*64;g.apply_walk(Vector2(.2,0),.1)
	check(empty_step.length()>0 and (g.deck-start).is_equal_approx(empty_step),"walking distance identical with empty and full inventory")
	g.deck=Vector2.ZERO;g.ashore=false;e.gear.bait=0;e.carry_id=""
	g.stow.step(.1);var displacement:float=g.stow.draft_change;var list:float=g.stow.list_angle
	e.carry_id="test-load";e.packages[e.carry_id]={"uid":"test-load","lot":-1,"kind":"Crate","lb":190.,"where":"hand"}
	g.deck.x=1.;g.stow.step(.1)
	check(g.stow.draft_change>displacement and g.stow.list_angle<list,"off-centre physical cargo still increases draft and changes heel")
	check(g.weather.world.sample(Vector2.ZERO,g.clock,2.).has("wind_ms"),"Forge 1.8.0 still samples weather in the loaded game")
	print("HOTFIX checks=",checks," failures=",failures)
	g.free();await process_frame;quit(int(failures>0))
