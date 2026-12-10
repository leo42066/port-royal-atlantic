extends SceneTree
const Gear=preload("res://fishing/gear.gd")
const Cat=preload("res://fishing/catalog.gd")
const Market=preload("res://provisions.gd")
const Method=preload("res://fishing/presentation.gd")
var silent:=AudioStreamGenerator.new()
var failures:=0
var checks:=0
var g
var a
var e
var port:int
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
	checks+=1
	if not ok:failures+=1
	print("F2 ","PASS " if ok else "FAIL ",msg)

func tap(code:Key):
	var key:=InputEventKey.new();key.keycode=code;key.physical_keycode=code;key.pressed=true
	a.input(key);key.pressed=false;a.input(key)

func click(down:bool,button:=1):
	var event:=InputEventMouseButton.new();event.button_index=button;event.pressed=down
	a.input(event)

func terms():
	var rows:Dictionary=Gear.D.data.species
	var count:=0
	for name in rows:
		var r:Dictionary=rows[name]
		if Cat.price(name)==r.raw and Cat.price(name,true)==r.grilled and r.preferences.size()==24 and 2.0 in r.preferences:count+=1
	check(count==43 and Cat.SPECIES.size()==43,"43 shared raw and grilled prices, 1032 compatibility cells")
	var art:=0
	for f in rows.values():
		if Gear.icon(f.id) and Gear.icon(f.id,true):art+=2
	for id in Gear.D.data.stock:
		if Gear.icon(id):art+=1
	check(art==140,"86 fish and 54 product thumbnails loaded")
	check(packages(),"54 approved packages, all regional purchase and persistence checks")
	var raw={"species":"Mahi-mahi","cooked":false}
	var quotes:=[]
	for pct in [0,9,10,24,25,49,50,74,75,89,90,99,100]:quotes.append(Cat.specialist(e,port,raw,pct,100))
	check(quotes==[14,14,11,11,9,9,7,7,5,5,2,2,0],"specialist rule boundary quotes "+str(quotes))
	check(e.fish_quote(raw,port)==6 and Cat.specialist(e,port,{"species":"Haddock","cooked":false},0,100)==0,"ordinary quote isolated and non-listed species refused")
	raw.cooked=true
	check(Cat.specialist(e,port,raw,0,100)==0 and e.fish_quote(raw,port)==7,"grilled fish restricted to ordinary merchants")
	var before:float=e.money
	Gear.purchase(e,port,"WholeShrimp",1,2)
	var key:="bait/WholeShrimp"
	var cells:Array=e.inventory_slots.grid(e)
	var split:=[]
	for cell in cells:
		if cell.get("key","")==key:split.append(cell.n)
	check(e.money==before-51. and Gear.count(e,"WholeShrimp")==120 and split==[64,56],"1 bulk pack → 120 portions in 64 + 56 stacks for 51 silver")
	var box:Dictionary=e.inventory_slots.recovery_chest(e)
	var idx:int=cells.find_custom(func(c):return c.get("key","")==key)
	check(e.inventory_slots.transfer(e,{},idx,box,0,27) and Gear.count(e,"WholeShrimp")==93 and e.inventory_slots.grid(e,box)[0].n==27,"split 27 portions into a physical chest")
	check(e.inventory_slots.transfer(e,box,0,{},idx,27) and Gear.count(e,"WholeShrimp")==120,"return portions without duplication")
	var snapshot:Dictionary=e.state().duplicate(true)
	snapshot.seafaring.gear.erase("angler");snapshot.seafaring.gear.pole=true;snapshot.seafaring.gear.bait=200
	e.restore(snapshot);a.saved_equipment()
	check(e.gear.bait==200 and a.bag.rods.size()==1 and Gear.problem(a.bag.rods[0],e)=="","200 legacy baits and fitted pole, no charge")
	var s:Dictionary=a.bag.rods[0]
	s.bait="WholeShrimp"
	g.helm=false;g.deck=Vector2(1.5,1.);g.yaw=1.57;g.pitch=.055;g.history_valid=false;g._process(.02)
	tap(KEY_TAB);tap(KEY_1);click(true);a.step(2.);click(false)
	check(a.mode and a.equipped and a.busy() and Gear.count(e,"WholeShrimp")==119,"Tab, rod 1, hold and release at Port Morant costs one portion")
	tap(KEY_TAB);check(a.mode and a.busy(),"uncleared rod blocks mode change")
	a.draw(g.clock)
	for i in 180:a.step(.02)
	check(s.cast.get("phase","")=="waiting" and Gear.count(e,"WholeShrimp")==119,"cast reaches water without charging again")
	for i in 4:Gear.purchase(e,port,"LightPole",1)
	Gear.purchase(e,port,"RailHolder",5)
	Gear.purchase(e,port,"LightPole",1)
	check(a.bag.rods.size()==5,"five setup limit, mounted and carried together")
	g.helm=false
	for i in 5:
		var rig:Dictionary=a.bag.rods[i]
		if i>0:
			for item in ["FineLineSpool","SmallHook","CorkButton","BarrelSwivel","FloatLeader"]:Gear.purchase(e,port,item,1)
			for k in ["line","hook","float","swivel","leader"]:Gear.fit(e,rig,k,s[k])
			a.select(i);click(true);a.step(2.);click(false)
		var m:Dictionary=a.Rail.fit(e.hull,1. if i<3 else -1.,-.35+.43*(i%3))
		a.rail_use({"point":m})
	# Queue simultaneous bites only after all five casts have been charged.
	for rig in a.bag.rods:
		if not rig.cast.is_empty():rig.cast.merge({"phase":"bite","age":0.,"species":"Lane snapper","power":1.,"grams":240,"cm":24.},true)
	a.draw(g.clock)
	tap(KEY_TAB);a.step(.24)
	check(not a.mode and a.carried().is_empty() and a.bag.rods.all(func(r):return r.cast.get("phase","")=="bite" and r.cast.age>0.),"five simultaneous mounted bites continue in normal mode")
	var place:Vector2=g.p
	g.write_save()
	check(g.read_save() and g.p==place and g.last_port==port,"save and resume at Port Morant")
	e=g.econ;a=g.angling
	check(a.bag.rods.size()==5 and a.bag.mounts.size()==5 and a.bag.rods[0].cast.phase=="bite" and Gear.count(e,"WholeShrimp")==119,"five live lines and bait survive reload")
	g.helm=false;tap(KEY_TAB)
	var target:Dictionary=a.bag.mounts[0]
	g.eye.global_position=g.vessel.to_global(target.at+Vector3(-.9,1.,0.))
	g.eye.look_at(g.vessel.to_global(target.at+Vector3.UP*.15))
	tap(KEY_E)
	check(a.equipped and a.bag.selected==0 and e.rod.get("phase","")=="bite","physical rail pickup preserves bite")
	click(true,2);click(false,2)
	check(e.rod.get("phase","")=="fight","manual strike")
	a.draw(g.clock)
	for i in 1600:
		if not a.busy():break
		a.pulling=e.rod.get("tension",90.)<59.
		a.step(1./30.)
	check(e.pantry.bag.size()==1,"controlled tension lands one fish")
	if e.pantry.bag.size()==1:
		var caught:Dictionary=e.pantry.bag.values()[0]
		var original:Dictionary=caught.duplicate(true)
		var duration:float=e.pantry.duration(caught)
		e.pantry.stack(0,caught.species,1);e.pantry.advance(duration+.1);e.pantry.collect(0,true,1)
		check(caught.cooked and e.pantry.bag.size()==1 and caught.species==original.species,"grill conversion")
		var basket:Dictionary=Market.rows(e,true,port)
		var start:float=e.money
		Market.checkout(e,port,true,{basket.keys().front():1})
		check(e.money>start and e.pantry.bag.is_empty(),"actual grilled sale")
		var id=e.pantry.add("Lane snapper",240,24.)
		start=e.money
		Market.checkout(e,port,true,{Market.rows(e,true,port).keys().front():1})
		check(e.money==start+3 and not e.pantry.bag.has(id),"actual raw sale")

func freight():
	e.now=500.
	check(e.ordinary_window(168.,0)==604800. and e.ordinary_window(300.,1)==864000.,"7 days and 300 NM + 1 stop = 10 days")
	e.money=35.
	e.serial+=1
	var lot:={"id":e.serial,"origin":port,"dest":0,"actor":"player","fee":100,"paid":20,"qty":4,"good":"Ship’s stores","service":true,"private":false,"deadline":501.,"done":1}
	e.lots.append(lot)
	for i in 3:
		var box:Dictionary=e.create_piece(lot,i,["hand","staged","deck"][i])
		if i==0:e.carry_id=box.uid
	var origin:String=e.career.region(e.atlas.ports[port])
	var rep:int=e.career.points(origin)
	e.now=501.;check(not e.check_deadlines(),"exact due instant inclusive")
	e.now=501.01
	check(e.check_deadlines() and e.carry_id=="" and e.job(lot.id)==null and not e.packages.values().any(func(b):return b.lot==lot.id),"expired freight recalled from hand, staging and deck")
	check(e.money==0 and e.gear.freight_debt==85 and e.career.points(origin)==rep-10 and not e.check_deadlines(),"one full fine, partial reversal and one origin penalty")
	e.restore(e.state().duplicate(true));e.money+=100.
	check(e.money==15. and e.gear.freight_debt==0. and not e.check_deadlines(),"shortfall survives reload and clears on income")
	e.make_board(port);e.board[0].bonus=0;e.board[0].service=true
	e.accept(0)
	var active:Dictionary=e.lots.back()
	check(active.deadline>=e.now+604800.,"ordinary signed offer has deadline")
	active.deadline=-1.
	e.restore(e.state().duplicate(true))
	check(e.lots.back().deadline>=e.now+604800.,"legacy ordinary contract gets fresh window")

func run():
	if OS.get_environment("PRA_GEAR_PACK")!="":silent.take_over_path("res://music/echoes.res")
	g=load("res://voyage.tscn").instantiate()
	root.add_child(g)
	g.voyage_music.engaged=true
	port=g.atlas.ports.find_custom(func(p):return p.name=="Port Morant")
	g.new_game(port,0,2);g.set_process(false);g.set_physics_process(false)
	a=g.angling;e=g.econ
	e.money=2000.;e.dice.seed=1691
	g._process(.02);g.hud()
	check(load("res://review/hotfix_tests/fishing_economy.gd").new().run(g),"repeatable fishing trials and market settlement")
	terms()
	freight()
	print("FISHING2 checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)

const APPROVAL=[[12, 4, 36, 11, 120, 34], [25, 3, 50, 6, 250, 26], [12, 5, 36, 14, 120, 52], [6, 6, 12, 11, 36, 30], [25, 2, 50, 4, 100, 7], [20, 4, 40, 7, 100, 17], [12, 6, 36, 17, 120, 51], [12, 12, 36, 33, 120, 102], [20, 6, 40, 11, 100, 26], [12, 5, 36, 14, 120, 51], [20, 5, 40, 9, 100, 22], [20, 5, 40, 9, 100, 22], [6, 8, 12, 15, 36, 41], [20, 5, 40, 9, 100, 22], [6, 9, 12, 17, 36, 47], [12, 6, 36, 17, 120, 51], [6, 10, 12, 19, 36, 52], [3, 9, 6, 17, 24, 62]]
func packages()->bool:
	var before:Dictionary=e.state().duplicate(true)
	var bought:=0
	var unavailable:=false
	var terms_ok:=true
	var ports:Dictionary={}
	for i in e.atlas.ports.size():
		var merch:Dictionary=e.atlas.ports[i]
		var names:=[]
		for id in Gear.D.data.baits.slice(0,18):
			if Gear.available(e,i,id):names.append(id)
		ports[merch.name]=names
		if not "ShrimpPieces" in names:terms_ok=false
	if OS.get_environment("F")!="":
		var log_file:=FileAccess.open(OS.get_environment("F")+"/ports.json",FileAccess.WRITE)
		log_file.store_string(JSON.stringify(ports));log_file.close()
	var fresh:int=e.atlas.ports.find_custom(func(loc):return "Earthworm" in ports[loc.name])
	if fresh<0:return false
	for j in 18:
		var id:String=Gear.D.data.baits[j]
		var loc:int=e.atlas.ports.find_custom(func(k):return id in ports[k.name])
		if loc<0 or Gear.D.data.stock[id].packages.size()!=3:return false
		for tier in 3:
			var units:int=APPROVAL[j][tier*2]
			var silver:int=APPROVAL[j][tier*2+1]
			var spec:Dictionary=Gear.D.data.stock[id].packages[tier]
			var prev:float=e.money
			var count:int=Gear.count(e,id)
			Gear.purchase(e,loc,id,1,tier)
			if spec.price==silver and spec.units==units and e.money==prev-e.merchant_price(silver,loc,true) and Gear.count(e,id)==count+units:bought+=1
		e.restore(before.duplicate(true));a.saved_equipment()
	check(bought==54 and terms_ok,"bought and validated %d packages across %d ports"%[bought,ports.size()])
	Gear.purchase(e,port,"Earthworm",1)
	unavailable=Gear.count(e,"Earthworm")==0 and e.money==before.money
	e.money=1
	Gear.purchase(e,fresh,"Earthworm",2,2)
	check(unavailable and e.money==1 and Gear.count(e,"Earthworm")==0,"local stock and insufficient funds refused")
	e.money=2000.
	Gear.purchase(e,fresh,"Earthworm",2,2)
	check(e.money==1932 and Gear.count(e,"Earthworm")==240,"two bulk packs give 240 earthworms for 68 silver")
	Gear.adjust(e,"Earthworm",-222)
	Gear.purchase(e,fresh,"Earthworm",1,1)
	Gear.purchase(e,fresh,"InsectLarva",1)
	var slots:Array=e.inventory_slots.grid(e)
	check(slots.any(func(c):return c.get("key","")=="bait/Earthworm" and c.n==54) and Gear.count(e,"InsectLarva")==25,"18 + 36 merge while larvae keep their own stack")
	var balance:float=e.money
	Gear.purchase(e,fresh,"InsectLarva",64,2)
	Gear.purchase(e,fresh,"InsectLarva",-1,0)
	Gear.purchase(e,fresh,"InsectLarva",1,-1)
	check(e.money==balance and Gear.count(e,"InsectLarva")==25,"overfull, negative and invalid orders leave stock and funds unchanged")
	e.restore(before.duplicate(true));a.saved_equipment()
	var persist:=true
	for j in 18:Gear.adjust(e,Gear.D.data.baits[j],j+1)
	for i in 2:
		if not g.write_save() or not g.read_save():persist=false
		for j in 18:
			if Gear.count(e,Gear.D.data.baits[j])!=j+1:persist=false
		if e.money!=before.money:persist=false
	check(persist,"all 18 quantities and silver survive two disk round trips")
	e.restore(before.duplicate(true));a.saved_equipment()
	var saved:Dictionary=e.state().duplicate(true)
	saved.seafaring.gear.erase("angler")
	saved.seafaring.packages["test"]={"uid":"test","equipment":"chest","where":"pickup","contents":{"pole":1,"bait":200}}
	e.restore(saved);a.saved_equipment()
	check(a.bag.rods.size()==1 and a.carried().is_empty() and e.packages.test.contents.bait==200,"legacy chest retains fitted pole and 200 bait")
	e.restore(before.duplicate(true));a.saved_equipment()
	var setup:=Gear.setup("LightPole",true)
	check(Gear.problem(setup,e).begins_with("Restock"),"depleted bait prevents casting")
	var peak:=Method.chances(68.,14.,30.,true,2,setup,0.)
	var low:=Method.chances(68.,14.,30.,true,7,setup,0.)
	setup.hook="SeaHook";setup.bait="CutHerring"
	peak=Method.chances(68.,14.,30.,true,2,setup,0.)
	low=Method.chances(68.,14.,30.,true,7,setup,0.)
	check(peak.get("Atlantic cod",0.)>low.get("Atlantic cod",0.),"Lofoten cod opportunity stronger in winter")
	g.open_desk("shop");g.desk_cmd("tackle",0)
	var page=g.outfitter
	page.choose_group("Bait");page.pick("ShrimpPieces");page.choose_package(2);page.adjust(1)
	var total:String=page.order_cost.text
	page.buy();page.buy()
	check(total=="Total   52 silver" and Gear.count(e,"ShrimpPieces")==200 and e.money==before.money-52,"repeat input blocked and bulk shop matches checkout")
	page.close();g.resume();e.restore(before.duplicate(true));a.saved_equipment();g._process(.02)
	return bought==54 and terms_ok and persist
