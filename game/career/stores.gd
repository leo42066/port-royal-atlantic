extends RefCounted
const TRIAL=preload("res://career/trial_balance.json")
const EXTRA={"mallet":"Ice mallet","coat":"Wool sea coat","salt":"Preserving salt"}
static func grams(key:String)->float:
	return TRIAL.data.item_grams.get(key,0.)
static func loose_pounds(equipment:String)->float:
	var key := "candles" if equipment=="candle" else equipment
	return grams(key)/preload("res://ui/weight.gd").GRAMS_PER_POUND

static func meal(item:Dictionary)->float:
	return float(item.grams) if item.get("grams",0)>0 else grams("provision")
static func meals(group:Dictionary)->float:
	var total:=0.
	for item in group.values():total+=meal(item)
	return total
static func carried(e)->float:
	var total:float=meals(e.pantry.bag)+grams("water")*e.water+grams("food")*e.food
	for key in ["bait","charcoal","candles","salt","coat","mallet","pole","hook"]:
		total+=float(int(e.gear.get(key,0)))*grams(key)
	for lamp in e.gear.lamps:
		if lamp.hull==-1 and not lamp.has("chest"):total+=grams("lantern")
	return total
static func chest(e,box:Dictionary)->float:
	var contents:Dictionary=box.contents
	var total:float=meals(contents.get("meals",{}))
	for key in contents:
		if key!="meals":total+=grams(key)*float(contents[key])
	for lamp in e.gear.lamps:
		if lamp.get("chest","")==box.uid:total+=grams("lantern")
	return total
static func fits(e,additional:float)->bool:
	return additional<=0. or carried(e)+additional<=TRIAL.data.personal_kg*1000.+.001
static func shop_weight(e,key:String)->float:
	if key in e.pantry.MARKETS:return grams("provision")
	return grams(key)
static func chest_fits(e,box:Dictionary,additional:float)->bool:
	return chest(e,box)+additional<=TRIAL.data.chest_kg*1000.+.001
