extends SceneTree
const Fish=preload("res://career/fisheries.gd")
const Catalog=preload("res://fishing/catalog.gd")
const Ledger=preload("res://career/ledger.gd")
const Project=preload("res://world/chart_projection.gd")
var failures:=0
var checks:=0
func check(ok:bool,label:String):
	checks+=1
	print("CAREER9 ", "PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _initialize():call_deferred("run")

func fishery(g,name:String,s:Dictionary)->bool:
	var rng:=RandomNumberGenerator.new();rng.seed=1691
	var at:=Project.point(s.fixture[0],s.fixture[1])
	# Sample actual navigable chart water and bathymetry around each reference fishery.
	for radius in [0.,300.,800.,1500.,3000.,6000.,11000.,17000.]:
		for a in 16:
			var spot:Vector2=at+Vector2.RIGHT.rotated(TAU*a/16.)*radius
			var depth:float=-g.atlas.height_at(spot)
			if depth<=1. or depth<s.depth[0] or depth>s.depth[1]:continue
			var coords:Vector2=g.geographic(spot)
			var offshore:bool=spot.distance_to(g.atlas.ports[g.atlas.nearest(spot)].p)>950. and depth>12.
			var pool:=Fish.coastal_population(coords.x,coords.y,depth,offshore,7)
			if pool.get(name,0.)<=0.:continue
			for draw in 1500:
				var catch_data:=Catalog.sample_table(rng,pool)
				if catch_data.species==name:
					return catch_data.grams>=s.grams[0] and catch_data.grams<=s.grams[1] and catch_data.power>0.
	return false

func contract(e,origin:int,dest:int,qty:int,fee:int,timed:=false)->Dictionary:
	e.make_board(origin)
	var lot:Dictionary=e.board[0].duplicate(true)
	e.serial+=1;lot.id=e.serial;lot.origin=origin;lot.dest=dest;lot.qty=qty;lot.fee=fee
	lot.service=true;lot.bonus=1 if timed else 0;lot.window=10.;lot.barrels=1;lot.lb=85
	e.board.push_front(lot);e.accept(0)
	return e.job(lot.id)

func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.new_game(0,0,2);g.set_process(false);g.set_physics_process(false)
	var e=g.econ;var rec=e.career
	check(Catalog.SPECIES.size()==43 and Fish.guide_rows().size()==43,"43 registered pole species and guide entries")
	for name in Fish.Expansion.data.species:
		var s:Dictionary=Fish.Expansion.data.species[name]
		var art:Texture2D=g.inventory.meal_icon(name,false);var done:Texture2D=g.inventory.meal_icon(name,true)
		var model=preload("res://fishing/display.gd").object(preload("res://fishing/gear.gd").D.data.species[name].id,2)
		check(fishery(g,name,s) and art!=done and art.get_width()==192 and done.get_width()==192 and not model.find_children("*","Skeleton3D",true,false).is_empty(),"mapped pole catch, raw/grilled art and model · "+name)
		model.free()
	var origin:int=Ledger.yard_index(g.atlas,"Port Royal");var dest:int=Ledger.yard_index(g.atlas,"Boston")
	var all_ports:bool=g.atlas.ports.all(func(port):return rec.Geography.data.ports.has(port.name) and rec.Geography.data.regions.has(rec.region(port)))
	check(all_ports and rec.Geography.data.regions.size()==28,"all 194 live ports map to the 28 regional accounts")
	var area:String=rec.region(g.atlas.ports[origin]);var other:String=rec.region(g.atlas.ports[dest])
	check(area=="Caribbean" and other=="New England" and rec.points(area)==200 and rec.points(other)==200,"regions start at Neutral 0%")
	rec.reputations[area]={"points":294}
	var lot:=contract(e,origin,dest,2,101)
	check(rec.points(area)==294 and rec.totals.accepted==1,"signing earns no reputation")
	var expected:int=rec.distance_gain(lot.contract_nm,false)
	var box:Dictionary=e.packages[str(lot.id)+"/0"];var second:Dictionary=e.packages[str(lot.id)+"/1"]
	var start:float=e.money;e.move_piece(box,"hand");e.deliver(box,dest)
	check(rec.points(area)==294 and not g.career_journal.receipt.visible and e.money==start+50,"partial freight credited once without reputation")
	e.move_piece(second,"hand");e.deliver(second,dest)
	check(rec.points(area)==294+expected and rec.level(rec.points(area))==3 and rec.points(other)==200 and g.career_journal.receipt.visible,"terminal delivery animates advancement exclusively at origin")
	check(e.money==start+101 and rec.totals.freight_income==101 and rec.totals.freight_lb==170 and rec.totals.barrels==1 and rec.totals.crates==1 and rec.totals.largest_contract==101 and rec.totals.earned==101,"contract cash, partial payments, weight and currency agree")
	e.deliver(second,dest);e.outcome(lot,"completed")
	check(rec.totals.completed==1 and e.money==start+101,"replayed delivery cannot award payment or reputation")
	var signed:=contract(e,origin,dest,1,70)
	e.abandon(signed.id)
	check(rec.points(area)==295 and rec.pending_notice.change==-5 and rec.level(rec.points(area))==2,"abandonment displays loss and crosses the demotion boundary")
	var timed:=contract(e,origin,dest,1,80,true)
	e.now=timed.deadline+1.;var failed_once:bool=e.check_deadlines()
	check(failed_once and not e.check_deadlines() and rec.totals.failed==1 and rec.pending_notice.change==-10 and rec.points(other)==200,"deadline failure records one originating-region penalty")
	var ai=lot.duplicate(true);ai.id=543210;ai.actor="employee";e.outcome(ai,"completed")
	var private_lot=lot.duplicate(true);private_lot.id=543211;private_lot.private=true;e.outcome(private_lot,"completed")
	check(not rec.outcomes.has("543210") and not rec.outcomes.has("543211"),"employee and private trade excluded")
	rec.reputations[area].points=0
	var offers:Array=[{"fee":100}];e.quote_posted(offers,origin);e.quote_posted(offers,origin)
	check(offers[0].fee==80 and e.merchant_price(100,origin,true)==110 and e.merchant_price(100,origin,false)==90 and not contract(e,origin,dest,1,90).is_empty(),"Very Low terms, no compounding or ordinary contract lockout")
	e.rod={"phase":"landed","species":"Red hind","grams":840,"cm":32.,"tracked_hook":true,"origin_zone":"Tropical Atlantic"}
	var landed:bool=e.land_fish(e.rod);var fish_id=e.pantry.bag.keys().back()
	check(landed and not e.land_fish(e.rod) and e.gear.catch_record["Red hind"]==1 and rec.heaviest["Red hind"]==840 and rec.record_species=="Red hind","landing registers each fish and its measured weight once")
	var before:float=e.money;e.board_port=origin;e.food_action(fish_id,"sell",false,true)
	check(rec.totals.fish_sold==1 and e.money-before==rec.totals.fish_income and rec.points(area)==0,"fish sale credits fishing income without reputation")
	var expiry_score:int=rec.points(area)
	var terminal:=contract(e,origin,dest,1,60)
	terminal.remaining_stops=1
	var staged:Dictionary=e.packages[str(terminal.id)+"/0"];e.move_piece(staged,"hand");e.deliver(staged,dest)
	check(rec.points(area)==expiry_score and not rec.outcomes.has(str(terminal.id)),"future intermediate stop cannot grant a terminal reward")
	var state:Dictionary=rec.state().duplicate(true)
	check(g.write_save("manual") and g.read_save() and e.career.state()==state and not g.career_journal.receipt.visible,"career round trip preserves progression, history and cleared notices")
	for ashore in [false,true]:
		g.ashore=ashore;g.menu("pause");g.menu_cmd("reputation")
		check(g.career_journal.page_box.visible and g.career_journal.list.get_child_count()>=4*rec.Geography.data.regions.size(),"regional journal accessible "+("in port" if ashore else "at sea"))
		g.menu_cmd("statistics");g.career_journal.select_group("Species records")
		check(g.career_journal.list.get_child_count()==43 and g.career_journal.page_box.visible,"per-species career page accessible "+("in port" if ashore else "at sea"))
	g.free();await process_frame;print("CAREER9 checks=",checks," failures=",failures);quit(int(failures>0))
