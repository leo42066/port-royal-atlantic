extends RefCounted
const Rules=preload("res://career/trial_balance.json")
const Yards=preload("res://world/yards.gd")
const Fleet=preload("res://fleet.gd")
const RIG=["Fore-and-aft · handy close-hauled","Small coastal rig · tight turning circle","Two-masted fore-and-aft rig","Ocean merchant rig · steady under load","Broad cargo hull · deliberate turn","Heavy ocean rig · long stopping distance","Naval rig · service vessel"]
static func timestamp(g,clock:float)->String:
	return Time.get_datetime_string_from_unix_time(floori((g.weather.world.utc(clock)-2440587.5)*86400.),true).left(16)+" UTC"
static func yard_index(a,name:String)->int:
	return a.ports.find_custom(func(town):return town.name==name)
static func offer(g,hull:int,source:int)->Dictionary:
	if hull<0 or hull>=6 or source<0 or source>=g.atlas.ports.size() or source==g.last_port:return {}
	var origin:String=g.atlas.ports[source].name
	if hull not in Yards.stock(origin):return {}
	var nm:float=g.atlas.length_between(source,g.last_port)/1852.
	var fee:=ceili(nm*float(Rules.data.import_fee_per_nm))
	return {"hull":hull,"source":source,"port":g.last_port,"nm":nm,"fee":fee,"total":Fleet.PRICES[hull]+fee,"arrival":g.clock+maxf(1.,nm*float(Rules.data.import_hours_per_nm))*3600.,"announced":false}
static func order(g,hull:int,source:int)->String:
	var q:=offer(g,hull,source)
	if q.is_empty() or not g.tied or not g.econ.commission.is_empty():return "Order unavailable."
	if not g.econ.gear.get("ship_order",{}).is_empty():return "Collect the outstanding order first."
	if g.econ.money<q.total:return "Insufficient silver."
	g.econ.career.add("ship_spent",q.total)
	g.econ.money-=q.total;g.econ.gear.ship_order=q
	return "Order placed. Return here after "+timestamp(g,q.arrival)+"."
static func collect(g)->String:
	var q:Dictionary=g.econ.gear.get("ship_order",{})
	if q.is_empty() or not g.tied or q.port!=g.last_port or g.clock<q.arrival:return "Your ship is unavailable here."
	if not g.econ.commission.is_empty() or g.econ.carry_id!="" or g.econ.occupied()>Fleet.SLOTS[int(q.hull)]:return "Finish the commission or clear your freight first."
	for box in g.econ.packages.values():
		if box.where in ["deck","hold","transit","hand"]:return "Set all freight and equipment ashore before exchanging hulls."
	var credit:=floori(.6*Fleet.PRICES[g.econ.hull])
	g.econ.career.add("ships_bought");g.econ.career.add("ships_sold")
	g.econ.money+=credit;g.econ.hull=q.hull;g.econ.coastal=false;g.econ.ocean_fit=false
	g.econ.builder=g.atlas.ports[q.source].name;g.econ.board_port=-1;g.econ.gear.erase("ship_order")
	g.econ.stow_for_exchange(g.last_port);g.build_ship();g.snap_berth()
	return "Imported ship collected · %d silver trade-in."%credit

static func depart(g):
	var contracts:=[]
	for lot in g.econ.lots:contracts.append(lot.id)
	g.econ.gear.leg={"from":g.last_port,"start":g.clock,"m":0.,"east":0.,"delivered":0,"earnings":0,"contracts":contracts}
static func movement(g,dt:=0.):
	var leg:Dictionary=g.econ.gear.get("leg",{})
	if leg.is_empty():return
	var delta:Vector2=g.atlas.world.near_to(g.p,g.last_p)-g.last_p
	leg["underway_s"]=float(leg.get("underway_s",0.))+(dt if not g.anchored and absf(g.speed)>.05 else 0.)
	leg["top_kn"]=maxf(float(leg.get("top_kn",0.)),absf(g.speed)*1.943844)
	leg.m+=delta.length();leg.east+=delta.x
	g.econ.gear.longitude_distance=float(g.econ.gear.get("longitude_distance",0.))+delta.x

static func arrive(g):
	var leg:Dictionary=g.econ.gear.get("leg",{})
	var history:Array=g.econ.gear.get("voyages",[])
	if not leg.is_empty():
		leg.to=g.last_port;leg.end=g.clock
		g.econ.career.voyage_finished(leg)
		g.econ.career.add("metres",leg.m);g.econ.career.add("underway_s",leg.get("underway_s",0.))
		g.econ.career.maximum("top_kn",leg.get("top_kn",0.))
		leg.discovery=not g.econ.seen.has(g.last_port)
		history.append(leg);g.econ.gear.voyages=history;g.econ.gear.erase("leg")
static func landed(e,box:Dictionary,port:int,pay:int):
	var records:Array=e.gear.get("voyages",[])
	if records.is_empty() or records[-1].to!=port:return
	var last:Dictionary=records[-1];last.earnings+=pay;last.delivered+=1
	if not box.lot in last.contracts:last.contracts.append(box.lot)
	var lot:Dictionary=e.job(box.lot)
	if not lot.get("private",false) and lot.done==lot.qty and int(lot.get("paid",0))>0 and lot.origin>=0:
		var distance:float=e.atlas.length_between(lot.origin,port)/1852.
		last.longest_freight_nm=maxf(float(last.get("longest_freight_nm",0.)),distance)
static func awards(g):
	var won:Dictionary=g.econ.gear.get("achievements",{})
	var regions:={}
	for id in g.econ.seen:regions[g.region_for(g.atlas.ports[int(id)])]=true
	var rules:Dictionary=Rules.data.achievements
	var events:={"Port discovery":g.econ.seen.size()>=int(rules.ports),"Regional explorer":regions.size()>=int(rules.regions),"Angler":g.econ.gear.get("catch_record",{}).size()>=int(rules.species),"Circumnavigation":absf(g.econ.gear.get("longitude_distance",0.))>=720000.,"Landmark visit":not g.econ.gear.get("landmark_visits",{}).is_empty()}
	var catches:Dictionary=g.econ.gear.get("catch_record",{})
	var all_species:bool=not catches.is_empty()
	for species in preload("res://fishing/catalog.gd").SPECIES:
		if int(catches.get(species,0))<=0:
			all_species=false
			break
	events["Every fish species"]=all_species
	for leg in g.econ.gear.get("voyages",[]):
		if float(leg.get("longest_freight_nm",0.))>=float(rules.long_freight_nm):events["Long-distance trader"]=true
		if g.region_for(g.atlas.ports[leg.from])!=g.region_for(g.atlas.ports[leg.to]) and leg.m>=float(rules.crossing_m):events["Ocean passage"]=true
	for key in events:
		if events[key] and not won.has(key):
			won[key]=g.clock;g.econ.money+=int(rules.rewards.get(key,0))
	g.econ.gear.achievements=won
static func pulse(g):
	if g.econ.check_deadlines():
		g.stow.sync();g.dirty_loads=true
		g.ui.message(g.econ.cargo_notice);g.write_save()
	if g.ashore:
		var visits:Dictionary=g.econ.gear.get("landmark_visits",{})
		for marker in g.atlas.ports[g.last_port].city.markers:
			if g.foot.distance_to(Vector2(marker[2],marker[3]))<maxf(12.,float(marker[5])*.75):
				visits[str(g.last_port)+"/"+str(marker[0])]=true
		g.econ.gear.landmark_visits=visits
	awards(g)
	var q:Dictionary=g.econ.gear.get("ship_order",{})
	if not q.is_empty() and not q.announced and g.clock>=q.arrival:
		q.announced=true;g.ui.message("Your ordered ship is ready at "+str(g.atlas.ports[q.port].name)+".")
static func clear_water(g,at:Vector2)->bool:
	var depth:float=maxf(.8,.6+g.stow.draft_change)
	if g.atlas.height_at(at)>-depth:return false
	for v in g.dock_contact.hull:
		if g.atlas.height_at(at+Vector2(v).rotated(g.heading))>-depth:return false
	var port:int=g.atlas.nearest(at)
	var harbor=g.ocean.harbors.get(port)
	if harbor:
		var where:Vector2=g.atlas.local_at(port,at);var yaw:float=g.heading-g.atlas.ports[port].angle
		if not g.dock_contact.sweep(harbor,where,yaw,where,yaw).is_empty():return false
	return true
static func boxed_in(g)->bool:
	if g.collision_timer<=0.:return false
	for i in 12:
		if clear_water(g,g.p+Vector2.from_angle(TAU*i/12.)*1.5):return false
	return true
static func rescue(g,confirm:bool)->String:
	if g.tied or g.ashore or absf(g.speed)>.45 or (clear_water(g,g.p) and not boxed_in(g)):return "Recovery requires a grounded or trapped hull."
	var fee:int=Rules.data.recovery_fee
	if g.econ.money<fee:return "Insufficient silver."
	for metres in range(1,81):
		var samples:=maxi(16,ceili(TAU*metres))
		for i in samples:
			var point:Vector2=g.p+Vector2.from_angle(TAU*i/samples)*metres
			if clear_water(g,point):
				if not confirm:return "Move %d m into clear water · %d silver"%[metres,fee]
				g.econ.money-=fee;g.p=point;g.speed=0.;g.turn=0.;g.anchored=true
				g.navigation_remainder=Vector2.ZERO;g.push_off_velocity=Vector2.ZERO;g.history_valid=false;g.plan_from_ship()
				return "Hull recovered · %d m · anchored in navigable water."%metres
	return "No suitable local recovery point within 80 m."
