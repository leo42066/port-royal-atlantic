extends RefCounted

const Catalog=preload("res://fishing/catalog.gd")
const MARKETS={"Beef":4,"Pork":3,"Vegetables":2}
const RAW_FULLNESS={"Beef":14,"Pork":12,"Vegetables":8}
const SLOTS=[1,1,2,2,4,4,4]
const PREMIUM=2
var bag:Dictionary={}
var locker:Dictionary={}
var grates:Array=[]
var next_id:=1
var rules:=ConfigFile.new()
var capacity:=1
var input_limit:=16
var output_limit:=8
var revision:=0
var food_clock:=0.
const Balance=preload("res://career/trial_balance.json")
func life(item:Dictionary)->float:
	return 3600.*float(Balance.data.salted_hours if item.get("salted",false) else (Balance.data.grilled_hours if item.cooked else Balance.data.raw_hours))
func remaining(item:Dictionary)->float:
	return maxf(0.,1.-(food_clock-float(item.get("fresh_since",0.)))/life(item)) if fish(item) else 1.
func preserve(item:Dictionary,salted:bool):
	var fraction:=remaining(item)
	item.salted=salted;item.cooked=not salted
	item.fresh_since=food_clock-(1.-fraction)*life(item)
# Approved balance in gameplay seconds.
const MEASURE_SECONDS := 1200.
const BURN_SECONDS := MEASURE_SECONDS*4.
var lit:=false
func ignite():lit=fuel_seconds>0.
var fuel_seconds:=BURN_SECONDS

func _init():
	rules.load("res://galley/cooking.cfg")
	input_limit=maxi(1,rules.get_value("stacks","input_limit",16))
	output_limit=maxi(1,rules.get_value("stacks","output_limit",8))
	for i in 4:grates.append({"input":[],"output":[],"elapsed":0.})

func select_hull(hull:int):
	capacity=SLOTS[clampi(hull,0,6)]

func data() -> Dictionary:
	return {"food_clock":food_clock,"bag":bag,"locker":locker,"grates":grates,"next":next_id,"fuel_seconds":fuel_seconds,"burn_capacity":BURN_SECONDS,"lit":lit}

func restore(data_in:Dictionary,legacy:Dictionary):
	food_clock=float(data_in.get("food_clock",0.))
	bag=data_in.get("bag",{}).duplicate(true)
	locker=data_in.get("locker",{}).duplicate(true)
	if data_in.has("grates"):grates=data_in.grates.duplicate(true)
	next_id=data_in.get("next",1)
	fuel_seconds=BURN_SECONDS*clampf(float(data_in.get("fuel_seconds",600.))/maxf(1.,data_in.get("burn_capacity",600.)),0.,1.)
	lit=data_in.get("lit",false) and fuel_seconds>0.
	for species in legacy:
		for i in int(legacy[species]):add(species)
	revision+=1

func add(species:String,grams:=0,cm:=0.) -> String:
	var id:=str(next_id)
	next_id+=1
	bag[id]={"id":id,"species":species,"grams":grams,"cm":cm,"cooked":false,"fresh_since":food_clock}
	revision+=1
	return id

func fish(item:Dictionary) -> bool:return not MARKETS.has(item.species)

func price(item:Dictionary) -> int:
	return Catalog.price(item.species)+(PREMIUM if item.cooked else 0) if fish(item) else 0

func fullness(item:Dictionary) -> int:
	if fish(item):return Catalog.price(item.species)*(15 if item.cooked else 5)
	var raw:int=RAW_FULLNESS[item.species]
	return roundi(raw*1.5) if item.cooked else raw

func title(item:Dictionary) -> String:
	return ("Spoiled " if remaining(item)<=0. else ("Salted " if item.get("salted",false) else ("Grilled " if item.cooked else "Raw ")))+str(item.species).to_lower()

func duration(item:Dictionary) -> float:
	var key:String=item.species
	if fish(item):
		var grams:int=item.grams
		if grams<=0:grams=Catalog.price(key)*125
		key="small_fish" if grams<=200 else "medium_fish" if grams<=600 else "large_fish"
	return maxf(.1,rules.get_value("time",key,60.))

func stack(kind:int,species:String,count:int) -> int:
	if kind<0 or kind>=capacity:return 0
	var slot:Dictionary=grates[kind]
	if not slot.input.is_empty() and slot.input[0].species!=species:return 0
	var amount:=0
	for id in bag.keys():
		if slot.input.size()>=input_limit or amount>=count:break
		var item:Dictionary=bag[id]
		if item.cooked or item.species!=species or remaining(item)<=0.:continue
		slot.input.append(item);bag.erase(id);amount+=1
	if amount:revision+=1
	return amount

func collect(kind:int,output:bool,count:int) -> int:
	if kind<0 or kind>=capacity:return 0
	var slot:Dictionary=grates[kind]
	var items:Array=slot.output if output else slot.input
	var n:=mini(items.size(),maxi(0,count))
	for i in n:
		# Return the tail of the queue first to preserve partially cooked food.
		var item:Dictionary=items.pop_back()
		bag[item.id]=item
	if slot.input.is_empty():slot.elapsed=0.
	if n:revision+=1
	return n

func can_cook(slot:Dictionary) -> bool:
	return not slot.input.is_empty() and slot.output.size()<output_limit and (slot.output.is_empty() or slot.output[0].species==slot.input[0].species)

func refuel() -> bool:
	if fuel_seconds>BURN_SECONDS*.75+.00001:return false
	fuel_seconds=minf(BURN_SECONDS,fuel_seconds+BURN_SECONDS*.25)
	revision+=1
	return true

func advance(dt:float):
	food_clock+=maxf(0.,dt)
	var available:=minf(maxf(0.,dt),fuel_seconds)
	if not lit:
		for i in capacity:
			if can_cook(grates[i]):ignite();break
	if not lit:return
	if available<=0.:return
	for i in capacity:
		var slot:Dictionary=grates[i]
		var remaining:=available
		while remaining>0. and can_cook(slot):
			var item:Dictionary=slot.input.front()
			var seconds:=duration(item)
			var needed:=maxf(0.,seconds-slot.elapsed)
			if remaining+.00000001<needed:
				slot.elapsed+=remaining
				remaining=0.
				break
			remaining-=needed
			slot.elapsed=0.
			slot.input.pop_front()
			preserve(item,false)
			slot.output.append(item)
			revision+=1

	fuel_seconds=maxf(0.,fuel_seconds-available)
	if fuel_seconds<=0.:lit=false

func exchange_ship():
	# All food and its identity travel with the owner when the old hull is sold.
	for i in capacity:
		collect(i,true,output_limit);collect(i,false,input_limit)
	for id in locker:bag[id]=locker[id]
	locker.clear();revision+=1
