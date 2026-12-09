extends RefCounted
const Stores=preload("res://career/stores.gd")
# Prices are expressed in half-silver units so an odd number of drinks or bait is exact.
const STOCK={
	"hook":["Rope hook · K on deck",16],"water":["Drinking water",1],"food":["Ship’s biscuit",4],"bait":["Fishing bait",1],
	"candles":["Spare candle",2],"charcoal":["Charcoal measure",4],"pole":["Fishing pole",24],
	"lantern":["Ship lantern with candle",12],"chest":["Wooden storage chest",50],"cask":["Water barrel · 100 drinks",100]}
const PICKUP_LIMIT=40
const WATER_DRINKS=100.
static func silver(half:int)->String:
	return str(half/2)+(".5" if half%2 else "")

static func rows(e,selling:bool,port:int)->Dictionary:
	var result:={}
	if selling:
		for item in e.pantry.bag.values():
			if not e.pantry.fish(item):continue
			var price:int=e.fish_quote(item,port)
			var key:String=e.pantry.title(item)
			if item.has("origin_zone"):key+=" · "+str(item.origin_zone)+" · "+str(price)
			if not result.has(key):result[key]={"title":key,"half":2*price,"ids":[],"limit":0}
			result[key].ids.append(item.id)
			result[key].limit+=1
		return result
	var latitude:=absf(float(e.atlas.ports[port].get("lat",0.)))
	for key in ["coat","mallet"]:
		if latitude<32.:continue
		var price:float=Stores.TRIAL.data[key+"_price"]
		result[key]={"title":Stores.EXTRA[key],"half":roundi(price*2.),"limit":0 if e.gear.get(key,false) else 1}
	for key in STOCK:
		var cap:=9999
		if key in ["pole","hook"]:cap=0 if e.gear[key] else 1
		if key in ["chest","cask"]:cap=PICKUP_LIMIT
		result[key]={"title":STOCK[key][0],"half":STOCK[key][1],"limit":cap}
	for key in e.pantry.MARKETS:
		result[key]={"title":"Raw "+key.to_lower(),"half":2*e.pantry.MARKETS[key],"limit":9999}
	for entry in result.values():entry.half=e.merchant_price(entry.half,port,true)
	for good in e.stocks[port]:
		var available:=int(e.stocks[port][good])
		if available>0:
			result["freight/"+good]={"title":good.capitalize()+" · Receiving A","good":good,"half":2*e.price(port,good,true),"limit":available}
	return result

static func line_price(e,port:int,row:Dictionary,n:int)->int:
	if not row.has("good"):return n*int(row.half)
	var total:=0
	for i in n:total+=2*e.price_for_stock(port,row.good,true,row.limit-i)
	return total

static func checkout(e,port:int,selling:bool,basket:Dictionary)->String:
	if basket.is_empty():return "Choose a quantity first."
	var stock:=rows(e,selling,port)
	var total:=0
	var freight_cost:=0
	for key in basket:
		var n= basket[key]
		if typeof(n)!=TYPE_INT or n<=0 or not stock.has(key) or n>stock[key].limit:return "Quantity unavailable. Review your order."
		var line:=line_price(e,port,stock[key],n)
		total+=line
		if stock[key].has("good"):freight_cost+=line
	if not selling:
		var personal_order:={}
		for key in basket:
			if key in ["chest","cask"] or key.begins_with("freight/"):continue
			var kind:String="raw/"+str(key) if e.pantry.MARKETS.has(key) else str(key)
			personal_order[kind]=basket[key]
		if not e.inventory_slots.accepts(e,personal_order):return "Inventory full. Reduce the order or move a stack into a chest."
	var funds:=roundi(float(e.money)*2.)
	if not selling and total>funds:return "Insufficient silver."
	# All quantities are validated before any item or silver changes hands.
	for key in basket:
		var n:int=basket[key]
		if key.begins_with("freight/"):
			for i in n:e.buy(port,stock[key].good)
		elif selling:
			e.career.add("fish_sold",n)
			for id in stock[key].ids.slice(0,n):e.pantry.bag.erase(id)
		else:
			match key:
				"water":e.water+=n
				"food":e.food+=n
				"charcoal","bait","candles","coat":e.gear[key]=int(e.gear.get(key,0))+n
				"mallet":e.gear.mallet=true
				"pole","hook":e.gear[key]=true
				"lantern":
					for i in n:e.gear.lamps.append(e.new_lantern())
				"cask","chest":
					for i in n:
						e.serial+=1
						var uid:="supply-"+str(e.serial)
						var box:={"uid":uid,"lot":-1,"serial":e.serial,"equipment":key,"port":port,"where":"pickup","kind":"Chest" if key=="chest" else "Barrel","lb":32 if key=="chest" else 140}
						if key=="cask":box["drinks"]=WATER_DRINKS
						else:box["contents"]={}
						e.packages[uid]=box
				_:
					for i in n:e.pantry.add(key)
	e.money=(funds+(total if selling else -total))*.5
	e.career.add("fish_income" if selling else "provision_spent",(total-freight_cost)*.5)
	e.pantry.revision+=1
	var note:="Sold for " if selling else "Purchased for "
	note+=silver(total)+" silver."
	if not selling and (basket.has("cask") or basket.has("chest")):note+=" Collect your equipment at the counter with G."
	return note

static func supply_name(box:Dictionary)->String:
	if box.equipment in ["lantern","candle"]:return box.kind
	return "Storage chest" if box.equipment=="chest" else "Water barrel (%d%%)"%ceili(box.drinks)

static func spill(box:Dictionary,up_dot:float,dt:float)->float:
	if box.get("equipment","")!="cask" or box.drinks<=0. or dt<=0.:return 0.
	var before:float=box.drinks
	var flow:=smoothstep(.12,.73,1.-up_dot)*4.
	box.drinks=maxf(0.,box.drinks-flow*dt)
	box.lb=20.+box.drinks*1.2
	return (before-box.drinks)/dt if box.drinks>0. else 0.

static func drink(e,box:Dictionary)->String:
	if e.thirst>=99.:return "Already hydrated."
	if box.drinks<.0001:return "The water barrel is empty."
	var amount:=minf(1.,box.drinks)
	e.career.add("water_consumed",amount)
	box.drinks-=amount
	box.lb=20.+box.drinks*1.2
	e.thirst=minf(100.,e.thirst+37.*amount)
	return "Drank from the barrel · %d%% remaining."%ceili(box.drinks)
