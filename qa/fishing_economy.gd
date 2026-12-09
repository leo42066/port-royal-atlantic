extends RefCounted
# Deterministic fishing trials. Only scenario inputs and the player's actions are scripted.
const Gear=preload("res://fishing/gear.gd")
const Method=preload("res://fishing/presentation.gd")
const Market=preload("res://provisions.gd")
var sim=preload("res://fishing/fight.gd").new()
var e
var errors:=0

func run(g):
	e=g.econ
	e.money=5000.
	var initial:Dictionary=e.state().duplicate(true)
	for row in e.board:
		if row.get("bonus",0)==0:
			print("ROUTE ",JSON.stringify([e.atlas.ports[row.dest].name,row.good,row.qty,row.fee,e.atlas.length_between(row.origin,row.dest)/1852.]))
	var trials:=[
		["Chicago",43.,-87.,8.,false,6,0,"Earthworm",1,1,900,0.],
		["Port Morant",17.89,-76.3,7.,false,1,0,"ShrimpPieces",2,1,900,0.],
		["Port Morant",17.89,-76.3,11.,false,1,1,"WholeShrimp",2,3,3600,0.],
		["Port Morant",17.89,-76.3,7.,false,1,2,"MetalSpoon",2,1,3600,0.],
		["Port Morant",17.6,-76.3,80.,true,7,3,"FlyingFish",4,5,3600,5.6],
		["Port Morant",17.6,-76.3,80.,true,7,3,"TrollingFeather",3,5,18000,5.6],
		["Kodiak",57.,-153.,65.,true,7,3,"AtlanticHerring",3,3,3600,5.6],
		["Kodiak",57.,-153.,65.,true,1,3,"AtlanticHerring",3,3,3600,5.6],
		["Bergen",68.,14.,40.,true,2,1,"CutHerring",3,3,3600,0.],
		["Bergen",68.,14.,40.,true,7,1,"CutHerring",3,3,3600,0.]
	]
	for row in trials:
		e.restore(initial.duplicate(true));e.dice.seed=16911209
		session.callv(row)
	e.restore(initial);g.angling.saved_equipment()
	print("ECONOMY trials=",trials.size()," errors=",errors)
	return errors==0

func sale(port:int,x:Dictionary):
	if e.pantry.bag.is_empty():return
	var order:={}
	for key in Market.rows(e,true,port):
		var row:Dictionary=Market.rows(e,true,port)[key]
		order[key]=row.limit
		if e.pantry.bag[row.ids[0]].cooked:x.grilled+=row.limit*row.half/2.
		else:x.raw+=row.limit*row.half/2.
	var start:float=e.money
	Market.checkout(e,port,true,order)
	x.gross+=e.money-start
	if not e.pantry.bag.is_empty():errors+=1

func session(town:String,lat:float,lon:float,depth:float,sea:bool,month:int,method:int,bait:String,hook:int,rods:int,seconds:int,kn:float):
	var port:int=e.atlas.ports.find_custom(func(k):return k.name==town)
	var food:=not Gear.fitted("bait",bait)
	var x:={"town":town,"month":month,"mode":Gear.TYPES[method],"bait":bait,"seconds":seconds,"rods":rods,"kit":0.,"bought":0,"cost":0.,"used":0,"landed":0,"missed":0,"lost":0,"snaps":0,"replacement":0.,"fuel":0.,"grilled":0.,"raw":0.,"gross":0.,"casts":0,"empty":0,"species":{}}
	var rig:Dictionary={"line":"FineLineSpool" if hook==1 else "HempSpool" if hook==2 else "TarredSeaSpool","hook":["SmallHook","FloatHook","SeaHook","OffshoreHook"][hook-1],"swivel":"BarrelSwivel","leader":Gear.LEADS[method]}
	if method==0:rig.float="CorkButton"
	if method==1:rig.sinker="PearSinker"
	if not food:rig.bait=bait
	var money:float=e.money
	var rod:String=["LightPole","MediumRod","HeavySeaRod","OffshoreRod"][hook-1]
	Gear.purchase(e,port,rod,rods)
	if rods>1:Gear.purchase(e,port,"RailHolder",rods)
	var rigs:Array=Gear.inventory(e).rods
	for what in rig.values():Gear.purchase(e,port,what,rods)
	for s in rigs:
		s.method=method
		for k in rig:
			if not Gear.fit(e,s,k,rig[k]):errors+=1;print("FIT ISSUE ",k)
		if food:s.bait=bait
		if Gear.problem(s)!="":errors+=1;print("SETUP ISSUE ",Gear.problem(s))
		s.next=0.
	x.kit=money-e.money
	if rigs.size()!=rods or not Gear.available(e,port,bait):errors+=1;return
	var occupied:=-1
	var tick:=.2
	var tier:=0 if seconds<3600 else 2
	var fuel_rate:float=Market.rows(e,false,port).charcoal.half/2./1200.
	var time_free:=0.
	for it in roundi(seconds/tick):
		var now_s:=it*tick
		for i in rods:
			var s:Dictionary=rigs[i]
			var r:Dictionary=s.cast
			if r.is_empty():
				if occupied>=0 or now_s<s.next or now_s<time_free:continue
				if food:
					if Gear.count(e,bait)==0:
						var bill:=Gear.quote(e,port,bait,1,tier)
						money=e.money
						Gear.purchase(e,port,bait,1,tier)
						if Gear.count(e,bait)!=bill.total:errors+=1;return
						x.bought+=bill.total;x.cost+=money-e.money
					Gear.adjust(e,bait,-1);x.used+=1
				x.casts+=1
				r.merge({"phase":"waiting","age":0.,"random_state":e.dice.randi(),"depth":.04,"wait":1. if method==2 else 24.,"progress":0.})
				time_free=now_s+3.
				continue
			if r.phase=="waiting":
				r.age+=tick
				var pull:bool=method==2 and fmod(r.age,5.)<4.
				Method.present(s,depth,tick,pull,false,false,kn)
				if pull:r.progress+=tick*2.1*s.speed*18./24.
				if r.progress>=100.:
					r.clear();x.empty+=1;continue
				r.wait-=tick
				if r.wait>0.000001:continue
				r.wait=1. if method==2 else 24.
				var weights:=Method.chances(lat,lon,depth,sea,month,s,kn)
				if not Method.draw(e.dice,r,weights,r.wait):continue
				r.phase="bite";r.age=-1.25
			elif r.phase=="bite":
				r.age+=tick
				if r.age>=clampf(7.5-r.power,3.5,7.):
					x.missed+=1;r.clear()
				elif occupied==-1 and now_s>=time_free and r.age>=(1. if rods==1 else 2.6):
					occupied=i
					var progress:float=r.progress
					sim.begin(r);r.progress=progress*.45
			elif r.phase=="fight":
				var result:String=sim.advance(r,tick,r.tension<60.,.25,s)
				if result=="":continue
				occupied=-1;time_free=now_s+3.
				if result=="land":
					r.phase="landing";r.origin_zone=Method.Waters.region(lat,lon);r.catch_lat=lat;r.catch_lon=lon;r.origin_port=port
					e.rod=r
					var species:String=r.species
					if not e.land_fish(r,true):errors+=1;return
					x.species[species]=x.species.get(species,0)+1;x.landed+=1
					if x.landed%2==0:
						var item:Dictionary=e.pantry.bag.values().back()
						var cook:float=e.pantry.duration(item)
						if e.pantry.fuel_seconds<cook:e.pantry.refuel()
						e.pantry.stack(0,species,1);e.pantry.advance(cook);e.pantry.collect(0,true,1)
						x.fuel+=cook*fuel_rate
					if e.pantry.bag.size()>=12:sale(port,x)
				else:
					x.lost+=1
					if result=="break":
						r.clear()
						x.snaps+=1
						money=e.money
						for k in ["hook","leader","bait"]:
							if k=="bait" and food:continue
							s[k]="";Gear.purchase(e,port,rig[k],1)
							if not Gear.fit(e,s,k,rig[k]):errors+=1;print("FIT ISSUE ",k)
						x.replacement+=money-e.money
						s.next=now_s+15.
					r.clear()
	sale(port,x)
	if x.raw+x.grilled!=x.gross or (food and Gear.count(e,bait)!=x.bought-x.used):errors+=1
	x.net=x.gross-x.cost-x.replacement-x.fuel
	print("TRIAL ",JSON.stringify(x))
