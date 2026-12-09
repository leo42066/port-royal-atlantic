extends SceneTree
const Fish=preload("res://career/fisheries.gd")
const Book=preload("res://career/ledger.gd")
const Shop=preload("res://provisions.gd")
const Catalog=preload("res://fishing/catalog.gd")
var failures:=0
func check(ok:bool,detail:String):
	print("MARKET ", "PASS " if ok else "FAIL ",detail)
	if not ok:failures+=1
func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.set_physics_process(false);g.set_process(false)
	g.new_game(0,0,0)
	var e=g.econ
	var pop:={}
	for zone in ["Great Lakes","Mississippi","St. Lawrence","North Pacific","Mediterranean","Temperate Atlantic","Tropical Atlantic","South Pacific","Indian Ocean","Baltic"]:
		for offshore:bool in [false,true]:
			for species in Fish.population(zone,10.,offshore,6):
				if Fish.population(zone,10.,offshore,6)[species]>0.:pop[species]=1
	for fish in Fish.Expansion.data.species:
		var row:Dictionary=Fish.Expansion.data.species[fish]
		var water:=Fish.coastal_population(row.fixture[0],row.fixture[1],clampi(25,row.depth[0],row.depth[1]),true,7)
		if water.get(fish,0.)>0.:pop[fish]=1
	check(Catalog.SPECIES.keys().all(func(species):return pop.has(species)),"all catalog species have catchable populations")
	e.gear.catch_record=pop.duplicate()
	e.gear.catch_record.erase("Scup")
	Book.awards(g)
	check(not e.gear.achievements.has("Every fish species"),"one species missing")
	e.gear.catch_record.Scup=1;Book.awards(g)
	check(e.gear.achievements.has("Every fish species"),"collection completed")
	var id:String=e.pantry.add("Atlantic bluefin tuna",4200,68.)
	var item:Dictionary=e.pantry.bag[id]
	item.merge({"origin_zone":"Temperate Atlantic","catch_lat":42.,"catch_lon":-69.})
	var port:int=Book.yard_index(g.atlas,"Nagasaki")
	e.board_port=port
	var row:Dictionary=Shop.rows(e,true,port)
	var price:int=e.fish_quote(item,port)
	var cash:float=e.money
	check(row.values().any(func(r):return id in r.ids and r.half==2*price),"provision counter uses payable quote")
	e.food_action(id,"sell",false,true)
	check(e.money==cash+price and not e.pantry.bag.has(id),"cash matches preview once")
	var dateline_item:={"species":"Pacific cod","origin_zone":"South Pacific","catch_lat":40.,"catch_lon":179.}
	check(Fish.quote(dateline_item,{"lat":40.,"lon":-179.},100)==Fish.quote(dateline_item,{"lat":40.,"lon":181.},100),"dateline price continuity")
	var test_item={"species":"Pacific cod","origin_zone":"South Pacific","catch_lat":40.,"catch_lon":179.,"cooked":false}
	var original_quote:int=e.fish_quote(test_item,port)
	e.stocks[port]["salted fish"]=0
	check(e.fish_quote(test_item,port)==original_quote,"fish prices are independent of salted freight stock")
	var b:Dictionary=e.board[0]
	b.qty=1;b.service=true;b.barrels=0;b.origin=0;b.dest=port;b.bonus=0;b.fee=40
	e.accept(0)
	if e.packages.is_empty():check(false,"freight accepted")
	else:
		g.last_port=0;Book.depart(g);g.last_port=port;Book.arrive(g)
		var box:Dictionary=e.packages.values()[0]
		e.move_piece(box,"hand");e.deliver(box,0);Book.awards(g)
		check(not e.gear.achievements.has("Long-distance trader"),"wrong destination earns no milestone")
		e.move_piece(box,"hand");e.deliver(box,port);Book.awards(g)
		check(e.gear.achievements.has("Long-distance trader"),"completed long-distance freight earns milestone")
		var awards:Dictionary=e.gear.achievements.duplicate()
		cash=e.money;Book.awards(g)
		check(g.write_save("manual") and g.read_save() and g.econ.gear.achievements==awards and g.econ.money==cash,"awards persist and cannot repeat")
	print("MARKET failures=",failures)
	g.free();await process_frame;quit(int(failures>0))
