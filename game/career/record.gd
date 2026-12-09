extends RefCounted
const Geography=preload("res://career/regions.json")
const LEVELS=["Very Low","Low","Neutral","High","Very High"]
const TERMS=[[-20,-10,10],[-10,-5,5],[0,0,0],[10,5,-5],[25,15,-15]]
var totals:Dictionary={}
var reputations:Dictionary={}
var heaviest:Dictionary={}
var record_species:=""
var outcomes:Dictionary={}
var pending_notice:Dictionary={}
var highest_points:=200
var active:=false

func region(town:Dictionary)->String:
	return Geography.data.ports.get(town.name,[town.get("reputation_region",town.name),""])[0]

func points(area:String)->int:
	return int(reputations.get(area,{}).get("points",200))

func level(score:int)->int:return mini(4,score/100)
func progress(score:int)->int:return score-level(score)*100
func label(score:int)->String:return "%s %d%%"%[LEVELS[level(score)],progress(score)]
func terms(area:String)->Array:return TERMS[level(points(area))]
func add(key:String,amount:float=1.)->void:
	if active and amount!=0.:totals[key]=float(totals.get(key,0.))+amount
func maximum(key:String,amount:float)->void:
	if active:totals[key]=maxf(float(totals.get(key,0.)),amount)
func money_changed(previous:float,current:float)->void:
	if current>previous:add("earned",current-previous)
	elif current<previous:add("spent",previous-current)
	maximum("high_balance",current)

func state()->Dictionary:
	return {"version":1,"totals":totals,"reputation":reputations,"heaviest":heaviest,"record_species":record_species,"outcomes":outcomes,"highest_points":highest_points}

func restore(data:Dictionary,e)->void:
	totals=data.get("totals",{}).duplicate(true);reputations=data.get("reputation",{}).duplicate(true)
	heaviest=data.get("heaviest",{}).duplicate(true);record_species=data.get("record_species","")
	outcomes=data.get("outcomes",{}).duplicate(true);highest_points=data.get("highest_points",200)
	pending_notice={};active=true
	if data.has("version"):return
	maximum("high_balance",e.money)
	for trip in e.gear.get("voyages",[]):
		voyage_finished(trip)
		maximum("longest_freight_nm",trip.get("longest_freight_nm",0.))
		add("metres",float(trip.get("m",0.)))
	# An active leg is shown live and added once at arrival.
	# The old log has actual recorded arrivals. Reopening a shop or board is not an arrival.
	add("visits",1)
	for lot in e.lots:
		if not lot.get("private",true):add("accepted")

func voyage_finished(trip:Dictionary)->void:
	add("sea_s",maxf(0.,float(trip.get("end",0.))-float(trip.get("start",0.))))
	add("voyages");add("dockings");add("visits")
	maximum("longest_voyage_m",float(trip.get("m",0.)))
	maximum("longest_voyage_s",maxf(0.,float(trip.get("end",0.))-float(trip.get("start",0.))))

func catch_landed(name:String,grams:int)->void:
	add("caught_g",grams)
	if grams>int(heaviest.get(name,0)):heaviest[name]=grams
	if record_species=="" or grams>int(heaviest.get(record_species,0)):record_species=name

func distance_gain(nm:float,across:bool)->int:
	if across and nm>=75.:return 10
	if nm<4.:return 1
	if nm<10.:return 2
	if nm<24.:return 4
	if nm<50.:return 6
	return 8

func settle(lot:Dictionary,status:String,atlas)->void:
	if lot.get("private",true) or lot.get("actor","player")!="player" or lot.get("origin",-1)<0:return
	var key:=str(lot.id)
	if outcomes.has(key):return
	var origin:Dictionary=atlas.ports[lot.origin]
	var dest:Dictionary=atlas.ports[lot.dest]
	var area:String=lot.get("origin_region",region(origin))
	var nm:float=lot.get("contract_nm",atlas.length_between(lot.origin,lot.dest)/1852.)
	var across:bool=Geography.data.ports.get(origin.name,["",""])[1]!=Geography.data.ports.get(dest.name,["",""])[1]
	var delta:=distance_gain(nm,across) if status=="completed" else (-5 if status=="abandoned" else -10)
	var before:=points(area);var after:=clampi(before+delta,0,500)
	var data:Dictionary=reputations.get(area,{})
	data.points=after;data[status]=int(data.get(status,0))+1;reputations[area]=data
	outcomes[key]=status;highest_points=maxi(highest_points,after);add(status)
	if status=="completed":
		maximum("largest_contract",lot.get("paid",0))
		maximum("longest_freight_nm",nm)
	pending_notice={"status":status,"origin":origin.name,"destination":dest.name,"area":area,"before":before,"after":after,"change":after-before,"paid":lot.get("paid",0)}
