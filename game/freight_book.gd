extends "res://commerce.gd"
const Stores=preload("res://career/stores.gd")

var health:=100.0
var pantry=preload("res://galley/pantry.gd").new()
const WHARF_BOARD_LIFE = 2700.0
var offers_by_port := {}
var packages: Dictionary = {}
const LANTERN_PRICE = 6
const INITIAL_GEAR = {"hook":false,"charcoal":0,"lamps":[], "ketch_lantern_received":false, "pole":false, "bait":0, "candles":0, "wax":100.0, "lit":false, "pole_out":false}
var gear:Dictionary = INITIAL_GEAR.duplicate(true)
const Salvage=preload("res://drift_casks.gd")
var flotsam:=RandomNumberGenerator.new()
var drift := {}
var next_drift := 0.0
var sea_time := 0.0
var rod := {}
var now := 0.0
var dice := RandomNumberGenerator.new()
var carry_id := ""
var cargo_turn := 0.0
var check_old_layout := false
var cargo_notice := ""

func initialize(a):
	super.initialize(a)
	dice.randomize()
	flotsam.randomize()
	next_drift=Salvage.interval(flotsam)*flotsam.randf_range(.15,1.)

func state() -> Dictionary:
	var result := super.state()
	result["health"]=health
	result["seafaring"] = {"pantry":pantry.data(),"freight_layout":2, "offers":offers_by_port, "packages":packages, "gear":gear, "drift":drift, "flotsam_state":flotsam.state, "drift_v2":true,"next_drift":next_drift, "sea_time":sea_time, "rod":rod, "dice":dice.state, "carry_id":carry_id, "cargo_turn":cargo_turn}
	return result

func restore(snapshot: Dictionary):
	super.restore(snapshot)
	health=clampf(float(snapshot.get("health",100.)),0.,100.)
	var extension: Dictionary = snapshot.get("seafaring", {})
	check_old_layout = int(extension.get("freight_layout",0)) < 2
	cargo_notice = ""
	offers_by_port = extension.get("offers", {}).duplicate(true)
	packages = extension.get("packages", {}).duplicate(true)
	gear=INITIAL_GEAR.duplicate(true)
	gear.merge(extension.get("gear", {}).duplicate(true), true)
	for box in packages.values():
		var kind:String=box.get("equipment","")
		if kind in ["candle","lantern"]:
			box.lb=Stores.loose_pounds(kind)
		if kind=="lantern":
			var index:int=box.get("lamp",-1)
			if index>=0 and index<gear.lamps.size() and gear.lamps[index].hull==-1:
				gear.lamps[index].hull=-3
	drift = extension.get("drift", {}).duplicate(true)
	if extension.has("flotsam_state"):flotsam.state=extension.flotsam_state
	else:flotsam.seed=int(extension.get("dice",1691))
	next_drift = extension.get("next_drift", next_drift)
	sea_time = extension.get("sea_time", 0.0)
	if not extension.has("drift_v2"):next_drift=sea_time+maxf(0.,next_drift-sea_time)*.4
	rod = extension.get("rod", {}).duplicate(true)
	pantry=preload("res://galley/pantry.gd").new()
	pantry.restore(extension.get("pantry",{}),gear.get("fish",{}))
	pantry.select_hull(hull)
	gear.erase("fish")
	if not rod.is_empty() and not rod.has("random_state"):
		gear.bait+=1
		rod.clear()
	if extension.has("dice"): dice.state = extension.dice
	carry_id = extension.get("carry_id", "")
	cargo_turn = extension.get("cargo_turn", 0.0)
	if extension.is_empty():
		for lot in lots:
			# Existing contracts keep their exact agreed total fee and delivered quantities.
			lot["paid"] = 0
			for i in lot.qty:
				var state_name := "staged"
				if i < lot.done: state_name = "done"
				elif i < lot.done + lot.aboard: state_name = "transit"
				elif i < lot.done + lot.aboard + lot.hand and carry_id == "": state_name = "hand"
				elif i < lot.done + lot.aboard + lot.hand: state_name = "shore"
				var box := create_piece(lot,i,state_name)
				if state_name == "hand": carry_id = box.uid
			recount(lot)
		board_port = -1
		board = []

func candidates(id: int) -> Array:
	var all_ports := []
	for n in atlas.ports.size():
		if n == id:continue
		var distance:float=atlas.length_between(n,id)
		# Retain every overseas destination while favoring regional work.
		var weight=18 if distance<13000 else (6 if distance<52000 else 1)
		for j in weight:all_ports.append(n)
	return all_ports

func offer_available(row:Dictionary)->bool:
	return row.service or (int(stocks[row.origin].get(row.good,0))>=int(row.qty) and need(row.dest,row.good)>=int(row.qty))

func make_board(id: int):
	var cache: Dictionary = offers_by_port.get(id,{})
	if not cache.is_empty() and now < cache.expires:
		board_port = id
		board = cache.rows
		# A merchant can reserve the stock or fill the demand after the board was posted.
		# Remove stale unsigned offers in place and keep the same refresh deadline.
		for index in range(board.size()-1,-1,-1):
			if not offer_available(board[index]):board.remove_at(index)
		return
	var rows := []
	var destinations := candidates(id)
	var local_stock: Dictionary = stocks[id].duplicate()
	for i in 12:
		var to: int = destinations[dice.randi_range(0,destinations.size()-1)]
		var sizes = [2,2,3,4,4,6,8,10,12,16,20,24]
		var quantity: int = sizes[dice.randi_range(0,sizes.size()-1)]
		var available := []
		for item in local_stock:
			if int(local_stock[item]) >= quantity and need(to,item) >= quantity: available.append(item)
		var service_goods = ["Ship’s stores","Mill supplies","Shipyard tools","Sailmaker’s canvas","Cooper’s empties"]
		var good: String = service_goods[dice.randi_range(0,4)] if available.is_empty() else available[dice.randi_range(0,available.size()-1)]
		var service_order := available.is_empty()
		if not service_order: local_stock[good] -= quantity
		var barrels := quantity if package_kind(good) == "Barrel" else 0
		if good in ["Ship’s stores","Mill supplies"]: barrels = dice.randi_range(1,quantity-1)
		var weight := dice.randi_range(7,23)*5
		var rate := maxi(2,roundi(float(freight_rate(id,to,quantity,good,service_order))/quantity))
		var bonus := 0
		if dice.randf() < .24: bonus = 5 if dice.randf()<.5 else 10
		var miles: float = atlas.length_between(id,to)
		serial += 1
		rows.append({"id":serial,"origin":id,"dest":to,"good":good,"qty":quantity,"fee":quantity*(rate+bonus),"rate":rate,"bonus":bonus,"barrels":barrels,"lb":weight,"service":service_order,"window":ceil(miles/2.45+320.+quantity*38.)})
	board_port = id
	board = rows
	offers_by_port[id] = {"expires":now+WHARF_BOARD_LIFE,"rows":rows}

func package_kind(good: String) -> String:
	return str(atlas.goods.get(good,["Barrel" if good in ["Cooper’s empties","Ship’s stores"] else "Crate"])[0])

func create_piece(lot: Dictionary, i: int, location: String) -> Dictionary:
	var uid := "%d/%d" % [lot.id,i]
	var barrel_count: int = lot.get("barrels", lot.qty if package_kind(lot.good)=="Barrel" else 0)
	var box := {"uid":uid,"lot":lot.id,"kind":"Barrel" if i<barrel_count else "Crate","lb":lot.get("lb",65),"where":location,"port":lot.origin,"serial":i}
	packages[uid] = box
	return box

func accept(index: int) -> String:
	if index<0 or index>=board.size(): return "Choose a posted shipment."
	var lot: Dictionary = board[index].duplicate(true)
	if not offer_available(lot):
		return "Another merchant filled this order."
	if not lot.service: stocks[lot.origin][lot.good] -= lot.qty
	lot.merge({"staged":lot.qty,"aboard":0,"hand":0,"done":0,"private":false,"paid":0,"lost":0,"deadline":now+lot.window if lot.bonus>0 else -1.0})
	lots.append(lot)
	for i in lot.qty: create_piece(lot,i,"staged")
	chosen=lot.id
	board.remove_at(index)
	return "Signed. Collect %d packages at Receiving A." % lot.qty

func buy(id: int, good: String) -> String:
	var cost := price(id,good,true)
	if int(stocks[id].get(good,0))<1 or money<cost: return "Insufficient stock or silver."
	money-=cost
	stocks[id][good]-=1
	for lot in lots:
		if lot.private and lot.origin==id and lot.good==good:
			create_piece(lot,lot.qty,"staged")
			lot.qty+=1
			lot.staged+=1
			chosen=lot.id
			return "One package is ready at Receiving A."
	serial+=1
	var lot := {"id":serial,"origin":id,"dest":-1,"good":good,"qty":1,"fee":0,"service":false,"private":true,"staged":1,"aboard":0,"hand":0,"done":0,"lb":70}
	lots.append(lot)
	chosen=serial
	create_piece(lot,0,"staged")
	return "One package is ready at Receiving A."

func recount(lot: Dictionary):
	var counts := {"staged":0,"aboard":0,"hand":0,"done":0,"lost":0,"water":0,"shore":0}
	for box in packages.values():
		if box.lot!=lot.id: continue
		var key: String = "aboard" if box.where in ["deck","hold","transit"] else box.where
		counts[key]+=1
	lot.merge(counts,true)

func transit_count() -> int:
	var count := 0
	for box in packages.values():
		if box.where == "transit": count += 1
	return count

func move_piece(box: Dictionary, location: String):
	if box.where=="hand": carry_id=""
	box.where=location
	if location=="hand":
		carry_id=box.uid
		if not box.has("equipment"):chosen=box.lot
	if not box.has("equipment"):recount(job(box.lot))

func retire_if_complete(lot: Dictionary):
	if lot.done+lot.get("lost",0)<lot.qty: return
	for uid in packages.keys():
		if packages[uid].lot==lot.id: packages.erase(uid)
	lots.erase(lot)

func lose_piece(box: Dictionary):
	if box.has("equipment"):
		packages.erase(box.uid)
		return
	var lot: Dictionary = job(box.lot)
	move_piece(box,"lost")
	retire_if_complete(lot)

func deliver(box: Dictionary, port: int) -> String:
	var lot: Dictionary = job(box.lot)
	if not lot.private and lot.dest!=port:
		if lot.origin==port:
			move_piece(box,"staged")
			return "Returned to the origin warehouse."
		return "Marked for %s." % atlas.ports[lot.dest].name
	if lot.get("salvage",false):return "Bring the cask aboard and open it on deck."
	if lot.private and lot.origin==port:
		move_piece(box,"staged")
		return "Returned to the origin warehouse."
	var pay := 0
	if lot.private:
		if need(port,lot.good)<1: return "The merchant has no open bid for this good."
		pay=price(port,lot.good,false)
	move_piece(box,"done")
	if not lot.service: stocks[port][lot.good]=stocks[port].get(lot.good,0)+1
	if not lot.private:
		if lot.get("bonus",0)>0:
			if lot.done==lot.qty and now<=lot.deadline: pay=int(lot.fee)
		else:
			# Preserve the promised total even on older, indivisible freight quotes.
			pay=floori(float(lot.fee)*lot.done/lot.qty)-int(lot.get("paid",0))
		lot["paid"]=int(lot.get("paid",0))+pay
	money+=pay
	preload("res://career/ledger.gd").landed(self,box,port,pay)
	var result := "%d/%d received · %d silver earned." % [lot.done,lot.qty,pay]
	if lot.get("bonus",0)>0 and now>lot.deadline: result="Late urgent freight · received · 0 silver."
	retire_if_complete(lot)
	return result

func take_drift_cask() -> Dictionary:
	var reward=drift.duplicate(true)
	serial+=1
	var lot={"id":serial,"origin":-1,"dest":-1,"good":"Drift cask","qty":1,"fee":0,"service":true,"private":true,"staged":0,"aboard":0,"hand":1,"done":0,"lb":65,"barrels":1,"salvage":true,"reward":reward}
	lots.append(lot)
	var box=create_piece(lot,0,"hand")
	carry_id=box.uid
	chosen=serial
	cargo_turn=0.
	drift.clear()
	return box

func open_drift_cask(box: Dictionary) -> String:
	var lot=job(box.lot)
	if lot==null or not lot.get("salvage",false):return ""
	var reward: Dictionary=lot.reward
	if not Stores.fits(self,Stores.grams(reward.item)*reward.amount):return "Bag too heavy. The barrel is still sealed."
	match reward.item:
		"food": food+=reward.amount
		"water": water+=reward.amount
		"bait": gear.bait+=reward.amount
		"silver": money+=reward.amount
	move_piece(box,"done")
	retire_if_complete(lot)
	if reward.item=="empty":return "Opened the barrel · Empty."
	return "Opened the barrel · %d %s."%[reward.amount,{"food":"rations","water":"drinks","bait":"bait","silver":"silver"}[reward.item]]

func new_lantern()->Dictionary:
	return {"hull":-1,"wax":100.0,"lit":false}

func pack_lanterns():
	for lamp in gear.lamps:
		if lamp.hull<0 or lamp.has("chest"):continue
		lamp.hull=-1
		lamp.lit=false

func trade_gear(item: String) -> String:
	var prices = {"pole":12,"bait":2,"candles":1,"lantern":LANTERN_PRICE}
	if not prices.has(item) or money<prices[item]: return "Insufficient silver."
	if item=="pole" and gear.pole: return "You already own a pole."
	if not Stores.fits(self,Stores.grams(item)*(4 if item=="bait" else 1)):return "Too heavy for your bag."
	money-=prices[item]
	match item:
		"lantern":
			gear.lamps.append(new_lantern())
			return "Ship lantern purchased. Open Inventory aboard to hang it."
		"pole":
			gear.pole=true
			return "Pole purchased. Equip it in Inventory and face open water."
		"bait": gear.bait+=4
		"candles": gear.candles+=1
	return "Purchased and added to your supplies."

func land_fish(catch_data:Dictionary,aboard:=false) -> bool:
	if not is_same(rod,catch_data) or rod.get("phase","")!="landing":return false
	var in_locker:bool=not Stores.fits(self,rod.grams)
	if in_locker and not aboard:
		rod.clear();return false
	var id:String=pantry.add(rod.species,rod.grams,rod.cm)
	for key in ["catch_lat","catch_lon","origin_port","origin_zone"]:
		if rod.has(key):pantry.bag[id][key]=rod[key]
	if in_locker:pantry.locker[id]=pantry.bag[id];pantry.bag.erase(id)
	var catches:Dictionary=gear.get("catch_record",{})
	catches[rod.species]=int(catches.get(rod.species,0))+1
	gear.catch_record=catches
	rod.clear()
	return true

func fish_quote(item:Dictionary,port:int)->int:
	if pantry.remaining(item)<=0.:return 0
	var base:int=pantry.price(item)
	if port<0 or port>=atlas.ports.size():return base
	var demand:float=float(need(port,"salted fish"))/maxi(1,target(port,"salted fish"))
	return preload("res://career/fisheries.gd").quote(item,atlas.ports[port],base,demand)

func food_action(id:String,action_name:String,aboard:=false,merchant:=false) -> String:
	var source:Dictionary=pantry.locker if aboard and pantry.locker.has(id) else pantry.bag
	if not source.has(id):return "This item is no longer available."
	var item:Dictionary=source[id]
	var caption:String=pantry.title(item)
	var msg:=""
	match action_name:
		"store":
			if not aboard or not pantry.bag.has(id):return ""
			pantry.locker[id]=item;msg="Stored aboard."
		"retrieve":
			if not aboard or not pantry.locker.has(id):return ""
			if not Stores.fits(self,Stores.meal(item)):return "Too heavy for your bag."
			pantry.bag[id]=item;msg="Moved to your inventory."
		"sell":
			if not merchant or not pantry.bag.has(id) or not pantry.fish(item):return ""
			if pantry.remaining(item)<=0.:return "This fish has spoiled."
			var price:=fish_quote(item,board_port)
			money+=price;msg="Sold %s for %d silver."%[caption.to_lower(),price]
		"eat":
			if pantry.remaining(item)<=0.:return "Spoiled fish cannot be eaten."
			if hunger>=100.:return "Already well fed."
			hunger=minf(100.,hunger+pantry.fullness(item));msg="Ate "+caption.to_lower()+"."
		"trash":msg="Discarded "+caption.to_lower()+"."
		_:return ""
	source.erase(id);pantry.revision+=1
	return msg

func provision(pack:bool)->String:
	if not Stores.fits(self,Stores.grams("food") if pack else 2.*Stores.grams("water")):return "Too heavy for your bag."
	return super.provision(pack)

func buy_ingredient(species:String) -> String:
	if not pantry.MARKETS.has(species):return ""
	var price:int=pantry.MARKETS[species]
	if money<price:return "Insufficient silver."
	if not Stores.fits(self,Stores.grams("provision")):return "Too heavy to carry."
	money-=price;pantry.add(species)
	return "Bought raw "+species.to_lower()+"."

func freight_label(box:Dictionary)->String:
	if box.has("equipment"):return str(box.kind)
	var lot=job(box.lot)
	if lot==null:return str(box.kind)
	var name:String=lot.good.capitalize()
	if lot.private:return name
	return "%s · To %s · #%d"%[name,atlas.ports[lot.dest].name,lot.id]

func salt_fish(box:Dictionary,species:String,count:int,take:bool)->String:
	if box.get("equipment","")!="salter" or count<=0:return "Choose a salting barrel."
	var src:Dictionary=box.cured if take else pantry.bag.duplicate()
	if not take:src.merge(pantry.locker)
	var selected:=[]
	var total:=0.
	for id in src:
		var meal:Dictionary=src[id]
		if meal.species!=species:continue
		if not take and (not pantry.fish(meal) or meal.cooked or meal.get("salted",false) or pantry.remaining(meal)<=0.):continue
		selected.append(id);total+=Stores.meal(meal)
		if selected.size()==count:break
	if selected.size()!=count:return "Selected quantity is unavailable."
	if take and not Stores.fits(self,total):return "Too heavy for your bag."
	if not take and (int(gear.get("salt",0))<count or box.uses<count):return "Need salt and remaining barrel uses."
	for id in selected:
		var meal:Dictionary=src[id]
		if take:pantry.bag[id]=meal
		else:
			pantry.preserve(meal,true);box.cured[id]=meal;pantry.bag.erase(id);pantry.locker.erase(id)
		src.erase(id)
	if not take:gear.salt-=count;box.uses-=count
	pantry.revision+=1
	return ("Retrieved " if take else "Salted ")+str(count)+" "+species+"."

func loaded_freight_lb()->float:
	var pounds:=0.
	for box in packages.values():
		if not box.has("equipment") and box.where in ["deck","hold","transit"]:pounds+=float(box.lb)
	return pounds
