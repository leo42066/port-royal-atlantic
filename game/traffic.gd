extends Node3D
var a
var econ
var ships: Array = []
var visuals: Dictionary = {}
const LANES = [[0, 1], [1, 2], [0, 3], [2, 5], [3, 4], [4, 6], [5, 7], [4, 8], [8, 9], [9, 16], [4, 16], [6, 10], [10, 11], [11, 12], [12, 13], [13, 14], [14, 15], [0, 15], [7, 5], [9, 4], [2, 0], [4, 10]]
# Additional sailings share real port pairs, with staggered departure phases.
const ATLANTIC = [[5,12],[12,5],[5,12],[12,5],[5,12],[12,5],[5,11],[11,5],[6,12],[12,6],[11,15],[12,5],[5,12],[12,5],[5,12]]
var weather
var distant_material:=ShaderMaterial.new()
const EXTRA=[[10,11],[11,10],[10,11],[11,12],[12,11],[13,12],[0,15],[15,0],[4,10],[10,4],[6,10],[10,6],[9,16],[16,9],[8,9],[14,15]]
var survey=preload("res://pilot.gd").new()
const AMERICAS=[[0,18],[18,17],[17,7],[17,21],[21,22],[22,23],[23,24],[24,25],[25,31],[31,32],[32,33],[33,34],[34,35],[34,36],[36,38],[38,37],[37,30],[30,29],[29,28],[28,27],[27,20],[20,26],[26,19],[19,20],[8,39],[39,40],[40,41],[41,42],[42,43],[43,18],[19,44],[44,45],[45,46],[46,47],[47,48]]
var expanded_survey=preload("res://pilot.gd").new()
var motion:Dictionary={}
var tracks := {}
var services:={}
var global_pairs:=[]
var claims:={}
const SHOW:=1750.
const KEEP:=2100.
const GRACE:=100.
const FLEET=preload("res://fleet.gd")
const RESPONSE=preload("res://sail_response.gd")
const YARDS=preload("res://world/yards.gd")
const MAX_SHIPS:=4
const CELL:=1000.
const COLUMNS:=720
var catalog:Array=[]
var sectors:Dictionary={} # Local buckets of immutable lane stations.
var pool:Dictionary={}
var dice:=RandomNumberGenerator.new()
var delay:=0.
var next_id:=1
var initial:=true

func sector(point:Vector2)->Vector2i:
	return Vector2i(posmod(floori(point.x/CELL),COLUMNS),floori(point.y/CELL))

func index_lanes():
	for row in catalog.size():
		var leg:Dictionary=catalog[row]
		var lane:=track(leg)
		if not lane.has("ends"):continue
		var steps:=ceili(lane.length/340.)
		for j in steps+1:
			var f:=float(j)/steps
			var pt:=station(leg,lane,f)
			var k:=sector(pt)
			if not sectors.has(k):sectors[k]=[]
			sectors[k].append(Vector4(row,f,pt.x,pt.y))

# Conservatively protect a mast-sized silhouette even at the edge of the lens.
# Horizontal field covers the full horizon, including while looking below deck.
func in_sight(point:Vector2,eye:Camera3D)->bool:
	if not eye:return false
	var v:=to_global(Vector3(point.x,0.,point.y))-eye.global_position
	var forward:Vector3=-eye.global_transform.basis.z
	var view:=Vector2(forward.x,forward.z)
	if view.length()<.01:return true
	var projection:=eye.get_camera_projection()
	var half_angle:=atan(1./projection.x.x)+.18
	return absf(view.angle_to(Vector2(v.x,v.z)))<half_angle

func seed_ship(p:Vector2,eye:Camera3D,mode:String,first:bool)->bool:
	var box:=sector(p)
	var choices:=PackedVector4Array()
	for y in range(-2,3):
		for x in range(-2,3):
			var k:=Vector2i(posmod(box.x+x,COLUMNS),box.y+y)
			if not sectors.has(k):continue
			for item:Vector4 in sectors[k]:
				var endpoint:=item.y==0. or item.y==1.
				if endpoint!=(mode=="dock"):continue
				var q:Vector2=a.world.near_to(Vector2(item.z,item.w),p)
				var dist:=p.distance_to(q)
				if mode=="dock":
					if dist>700.:continue
				elif mode=="arrival":
					if dist>900. or dist<250.:continue
				elif dist>SHOW or dist<(450. if first else 780.):continue
				choices.append(item)
	for trial in mini(choices.size(),48):
		var at:=dice.randi_range(trial,choices.size()-1)
		var item:=choices[at];choices[at]=choices[trial]
		var s:Dictionary=catalog[int(item.x)].duplicate()
		if pool[s.type].is_empty():continue
		var lane:=track(s)
		var f:=float(item.y)
		var flip:=dice.randf()<.5
		var port_a:Vector2=a.world.near_to(station(s,lane,0.),p)
		var port_b:Vector2=a.world.near_to(station(s,lane,1.),p)
		if mode=="dock":flip=f>.5
		elif mode=="arrival" or (not first and minf(p.distance_to(port_a),p.distance_to(port_b))<650.):
			if minf(p.distance_to(port_a),p.distance_to(port_b))>700.:continue
			flip=p.distance_to(port_a)<p.distance_to(port_b)
		if flip:
			var old=s.a;s.a=s.b;s.b=old;f=1.-f
		s.s=a.length_between(s.a,s.b)*(f+dice.randf_range(-65.,65.)/lane.length)
		prepare(s,lane)
		if mode=="dock":
			if claims.has(int(s.a)):continue
			s.distance=0.;s.s=0.;s.phase="berthed";s.canvas=0.;s.wait=dice.randf_range(75.,175.)
			s.at=position_on(s,lane,0.);s.bow=(s.at-position_on(s,lane,3.)).angle()
		elif float(lane.length)-s.distance<float(berth(s,lane,false).warp)+100.:continue
		var point:Vector2=a.world.near_to(s.at,p)
		if p.distance_to(point)>SHOW:continue
		if not first and (p.distance_to(point)<650. or in_sight(point,eye)):continue
		var clear:=true
		for other in ships:
			if point.distance_to(a.world.near_to(other.at,point))<170.:clear=false;break
		if not clear:continue
		s.uid=next_id;next_id+=1
		s.away=0.
		if s.phase=="berthed":claims[int(s.a)]=s.uid
		cargo(s);ships.append(s);assign(s)
		return true
	return false

func schedule(dt:float,p:Vector2,clock:float,world,w:float,eye:Camera3D=null):
	if dt<=0.:return
	delay-=dt
	if delay<=0.:
		if initial:
			var port:=seed_ship(p,null,"dock",true)
			if port:seed_ship(p,null,"arrival",true)
			seed_ship(p,null,"sea",true)
			initial=false
			delay=dice.randf_range(65.,140.) if ships.size() else 12.
		elif ships.size()<MAX_SHIPS:
			delay=dice.randf_range(110.,220.) if seed_ship(p,eye,"sea",false) else dice.randf_range(8.,17.)
		else:delay=10.
	update(dt,p,clock,world,w)

func snapshot()->Dictionary:
	return {"version":1,"next":next_id,"delay":delay,"seed":dice.seed,"state":dice.state,"initial":initial,"claims":claims.duplicate()}

func reset_views():
	for i in visuals.keys():recycle(i)
	motion.clear();wind_cache.clear();claims.clear()

func recycle(i:int):
	if not visuals.has(i):return
	var boat=visuals[i]
	crew(boat,INF,0.,Vector3.ZERO)
	boat.hide()
	boat.process_mode=Node.PROCESS_MODE_DISABLED
	pool[boat.kind].append(boat)
	visuals.erase(i);motion.erase(i);wind_cache.erase(i)

func refund(s:Dictionary):
	var n:=int(s.get("n",0))
	if n>0:
		var k:=str(s.b)+"/"+str(s.g)
		econ.inbound[k]=maxi(0,int(econ.inbound.get(k,0))-n)
		econ.stocks[s.a][s.g]=int(econ.stocks[s.a].get(s.g,0))+n
		s.n=0

func restore_local(meta:Dictionary,p:Vector2):
	reset_views()
	var old:=ships
	ships=[]
	var legacy:=int(meta.get("version",0))<1
	next_id=int(meta.get("next",1))
	if not legacy:
		dice.seed=int(meta.seed);dice.state=int(meta.state)
	delay=float(meta.get("delay",10.))
	initial=bool(meta.get("initial",false))
	var local:Array=[]
	for s in old:
		if not s.has("distance"):prepare(s,track(s))
		if legacy and p.distance_to(a.world.near_to(s.at,p))>KEEP:
			refund(s);continue
		local.append(s)
	if legacy:
		local.sort_custom(func(u,v):return p.distance_squared_to(a.world.near_to(u.at,p))<p.distance_squared_to(a.world.near_to(v.at,p)))
	for s in local:
		if ships.size()>=MAX_SHIPS or pool[s.type].is_empty():refund(s);continue
		if legacy:
			s.uid=next_id;next_id+=1;s.away=0.
		if s.phase in ["berthed","warp_out","turn_out"]:claims[int(s.a)]=s.uid
		elif s.phase in ["turn_in","warp_in"]:claims[int(s.b)]=s.uid
		assign(s);ships.append(s)
	if not legacy and meta.has("claims"):
		for id in meta.claims:
			if visuals.has(meta.claims[id]):claims[id]=meta.claims[id]
	if legacy and ships.is_empty():initial=true;delay=0.

func glide(dt:float):
	for i in motion.keys():
		if not visuals.has(i):
			motion.erase(i);continue
		var key:Array=motion[i]
		key[2]=minf(1.,float(key[2])+dt/.10)
		visuals[i].transform=(key[0] as Transform3D).interpolate_with(key[1],key[2])
var wind_cache := {}
const Lanterns=preload("res://weather/lanterns.gd")

func setup(atlas, e):
	reset_views()
	a = atlas
	survey.select(0,atlas.origins)
	expanded_survey.select(17,atlas.origins)
	econ = e
	wind_cache.clear()
	distant_material.shader=preload("res://environment/distant-wick.gdshader")
	distant_material.render_priority=1
	if tracks.is_empty():
		var baked:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/traffic_lanes.json"))
		for key in baked:
			var points:=PackedVector2Array()
			var lengths:=PackedFloat32Array()
			var distance:=0.
			for xy in baked[key]:
				var point:=Vector2(xy[0],xy[1])
				if not points.is_empty():distance+=point.distance_to(points[-1])
				points.append(point)
				lengths.append(distance)
			tracks[key]={"points":points,"lengths":lengths,"length":distance}
		for pair in AMERICAS:
			var lo:=mini(pair[0],pair[1]);var hi:=maxi(pair[0],pair[1])
			var points:PackedVector2Array=a.route(lo,hi)
			var lengths:=PackedFloat32Array([0.])
			for j in range(1,points.size()):lengths.append(lengths[-1]+points[j].distance_to(points[j-1]))
			for group in 3:tracks["%d-%d/%d"%[lo,hi,group]]={"points":points,"lengths":lengths,"length":lengths[-1]}
		var routes:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/merchant_berths.json"))
		for key in routes:
			var pt:=PackedVector2Array()
			var ls:=PackedFloat64Array()
			var distance:=0.
			for xy in routes[key][0]:
				var next:=Vector2(xy[0],xy[1])
				if pt.size():distance+=next.distance_to(pt[-1])
				pt.append(next);ls.append(distance)
			services[key]={"points":pt,"lengths":ls,"length":distance,"ends":[routes[key][1],routes[key][2]]}
	global_pairs.clear()
	for row in a.world.mesh.traffic:global_pairs.append([int(row[0]),int(row[1])])
	ships.clear();initial=true;next_id=1;delay=0.;dice.randomize()
	if catalog.is_empty():
		build_catalog();index_lanes()
		for home in YARDS.HOME:YARDS.prepare_texture(home)
		for kind in FLEET.KINDS.size():
			pool[kind]=[]
			for copy in 2:pool[kind].append(build_model(kind))

func build_catalog():
	var schedules:=LANES+ATLANTIC+EXTRA+AMERICAS+global_pairs
	for i in schedules.size():
		var pair=schedules[i]
		catalog.append({"a":pair[0],"b":pair[1],"s":0.,
			"pilot":2,"wait":0.,"type":i%7 if i<LANES.size() or i>=37 else [2,3,4,2,5,3,0,2,3,2,4,2,3,4,2][i-LANES.size()],
			"g":"","n":0})
		if maxi(pair[0],pair[1])>=49 and i%9!=0:
			var nearest=""
			var best=INF
			var yards=preload("res://world/yards.gd")
			for n in a.ports.size():
				var home:String=a.ports[n].name
				if not yards.HOME.has(home):continue
				var dist:float=a.length_between(n,pair[i%2])
				if dist<best:nearest=home;best=dist
			if nearest!="":
				catalog.back()["builder"]=nearest
				catalog.back()["type"]=yards.stock(nearest)[(i/2)%2]

func cargo(s):
	for g in econ.stocks[s.a]:
		var n = mini(3, mini(econ.need(s.b, g), int(econ.stocks[s.a][g])))
		if n > 0:
			var k = str(s.b) + "/" + str(g); econ.inbound[k] = int(econ.inbound.get(k, 0)) + n
			econ.stocks[s.a][g] -= n; s.g = g; s.n = n; return
func track(s:Dictionary)->Dictionary:
	var k:="%d-%d/%d"%[mini(s.a,s.b),maxi(s.a,s.b),int(s.type)]
	if services.has(k):return services[k]
	if maxi(s.a,s.b)>=49:
		services[k]=world_track(mini(s.a,s.b),maxi(s.a,s.b),int(s.type));return services[k]
	var prefix:="%d-%d/"%[mini(s.a,s.b),maxi(s.a,s.b)]
	for id in services:
		if id.begins_with(prefix):return services[id]
	return old_track(s)

func old_track(s:Dictionary)->Dictionary:
	var group:int=[0,0,1,1,2,2,2][s.type]
	return tracks["%d-%d/%d"%[mini(s.a,s.b),maxi(s.a,s.b),group]]

func station(s:Dictionary, lane:Dictionary, fraction:float)->Vector2:
	var along:=clampf(fraction,0.,1.) if int(s.a)<int(s.b) else 1.-clampf(fraction,0.,1.)
	var at:=along*float(lane.length)
	var j:=clampi(lane.lengths.bsearch(at),1,lane.points.size()-1)
	var part:=inverse_lerp(float(lane.lengths[j-1]),float(lane.lengths[j]),at)
	return lane.points[j-1].lerp(lane.points[j],clampf(part,0.,1.))

func arrive(s:Dictionary,i:int):
	if s.n>0:
		var key=str(s.b)+"/"+str(s.g)
		econ.inbound[key]=maxi(0,int(econ.inbound.get(key,0))-int(s.n))
		econ.stocks[s.b][s.g]=int(econ.stocks[s.b].get(s.g,0))+int(s.n)
	var old=s.a
	s.offset=0.;s.slope=0.;s.speed=0.;s.erase("check_at");s.a=s.b;s.b=old;s.s=0.;s.phase="berthed";s.wait=150.+(i%5)*31.;s.n=0;s.g=""
	cargo(s)

func berth(s:Dictionary,lane:Dictionary,departure:bool)->Dictionary:
	return lane.ends[0 if (int(s.a)<int(s.b))==departure else 1]

func position_on(s:Dictionary,lane:Dictionary,metres:float)->Vector2:
	return station(s,lane,metres/float(lane.length))

func prepare(s:Dictionary,lane:Dictionary):
	var d:float=clampf(float(s.s)/a.length_between(s.a,s.b),0.,1.)*float(lane.length)
	if not s.has("pilot"):
		# Map an earlier lane station to the closest spot on this sailing.
		var t:=old_track(s)
		var old:=station(s,t,float(s.s)/a.length_between(s.a,s.b))
		var best:=INF
		for j in range(1,lane.points.size()):
			var u:Vector2=lane.points[j-1]
			var q:=Geometry2D.get_closest_point_to_segment(old,u,lane.points[j])
			if old.distance_squared_to(q)<best:
				best=old.distance_squared_to(q);d=lane.lengths[j-1]+q.distance_to(u)
		if s.a>s.b:d=lane.length-d
	s.pilot=2
	d=clampf(d,float(berth(s,lane,true).warp)+1.,lane.length-float(berth(s,lane,false).warp)-22.)
	s.distance=d;s.at=position_on(s,lane,d);s.rem=Vector2.ZERO
	s.bow=(position_on(s,lane,d+2.)-s.at).angle()
	s.phase="sea";s.wait=0.;s.erase("check_at");s.canvas=.66;s.trim=.35
	s.speed=clampf(float(s.get("speed",0)),0.,3.5)
	s.side=1;s.offset=0.

func local_wind(i:int,at:Vector2,time:float)->Vector2:
	if not wind_cache.has(i) or abs(time-float(wind_cache[i][0]))>1.1:
		wind_cache[i]=[time,weather.conditions(at,time).flow]
	return wind_cache[i][1]

func move_merchant(s:Dictionary,lane:Dictionary,i:int,air:Vector2,dt:float):
	var d:float=s.distance
	var start:float=berth(s,lane,true).warp
	var stop:float=lane.length-float(berth(s,lane,false).warp)
	var length:float=FLEET.LENGTH[s.type]
	# Standard freight packages use the same rated payload as player stowage.
	var kg:float=s.get("load_kg",float(s.n)*float(s.get("package_lb",65.))*.453592)
	var fill:float=kg/(FLEET.SLOTS[s.type]*30.)
	var rate:=RESPONSE.rudder(s.type,s.speed,fill)
	var phase:String=s.phase
	if phase!="sea":
		s.canvas=move_toward(s.canvas,0.,dt*.085)
		if phase=="berthed":
			s.wait=maxf(0.,s.wait-dt)
			if s.wait<=0.:s.phase="warp_out"
		elif phase=="warp_in" or phase=="warp_out":
			var limit:float=start if phase=="warp_out" else float(lane.length)
			s.speed=move_toward(s.speed,minf(.88,sqrt(maxf(0.,.25*(limit-d)))),dt*.14)
			d=minf(limit,d+maxf(.045,s.speed)*dt)
			s.at=position_on(s,lane,d);s.rem=Vector2.ZERO
			if d>=limit:
				if phase=="warp_in":
					arrive(s,i);d=0.
				else:s.phase="turn_out";s.speed=0.
		else:
			var head:float=(position_on(s,lane,d+4.)-s.at).angle()
			s.bow=rotate_toward(s.bow,head,dt*(.10*sqrt(15./length)))
			if absf(angle_difference(s.bow,head))<.003:
				s.phase="sea" if phase=="turn_out" else "warp_in"
				if phase=="turn_out":claims.erase(int(s.a))
		s.distance=d
		return
	# Reserve each harbor's working berth before entering its maneuvering area.
	var room:bool=not claims.has(int(s.b)) or claims[int(s.b)]==i
	if stop-d<75. and room:claims[int(s.b)]=i
	var limit:=stop if room else stop-60.-float(i%4)*7.
	var center:=position_on(s,lane,d)
	var tangent:=(position_on(s,lane,minf(d+3.,stop))-position_on(s,lane,maxf(start,d-3.))).normalized()
	var to_goal:Vector2=position_on(s,lane,limit)-s.at
	var remain:=maxf(to_goal.length(),limit-d)
	if to_goal.length()<.18 and limit-d<1.:
		s.speed=0.
		if room:
			s.phase="turn_in";s.distance=stop;s.at=position_on(s,lane,stop);s.rem=Vector2.ZERO
		return
	var normal:=Vector2(-tangent.y,tangent.x)
	var off:float=(s.at-center).dot(normal)
	s.offset=off
	if not s.has("check_at") or center.distance_squared_to(s.check_at)>576.:
		var navi=expanded_survey if maxi(s.a,s.b)>=17 else survey
		var width:=0.
		for j in range(1,7):
			var safe:=true
			for step in [0.,60.,110.]:
				for dir in [1.,-1.]:
					var check:=center+tangent*float(step)+normal*(16.*j*float(dir))
					if maxi(s.a,s.b)>=49:
						if a.world.tile(check)<0:safe=false
					elif navi.direction(navi.cell(check))==255:safe=false
			if not safe:break
			width=j*16.
		s.width=width;s.check_at=center
	var width:float=minf(maxf(7.,s.width-10.),minf((stop-d)*.25,(d-start)*.25+5.))
	var upwind:=-air.normalized()
	var side:int=s.side
	if off*side>=maxf(4.,width-8.):side=-side
	s.side=side
	var aim:Vector2=position_on(s,lane,minf(limit,d+clampf(length*.65,9.,19.)))-s.at
	var target_bow:=aim.angle()
	if room and remain<7. and off*off<9.:
		# Within actual line-handling range the crew takes up the mooring line.
		s.phase="warp_in";return
	if absf(tangent.angle_to(upwind))<.89:
		var order:=tangent.angle_to(upwind)+side*1.03
		target_bow=tangent.angle()+order
	elif absf(angle_difference(target_bow,upwind.angle()))<.91:
		target_bow=upwind.angle()+signf(upwind.angle_to(tangent))*.94
	s.bow=rotate_toward(s.bow,target_bow,rate*dt)
	var forward:=Vector2.from_angle(s.bow)
	var wind_angle:=absf(forward.angle_to(-air+forward*float(s.speed)))
	var true_angle:=absf(forward.angle_to(upwind))
	var pressure:=RESPONSE.drive(int(s.type)==0,wind_angle,true_angle)
	var canvas:=clampf(.69*7./maxf(7.,air.length()),.38,.69)
	canvas*=lerpf(.16,1.,smoothstep(0.,64.,remain))
	s.canvas=move_toward(float(s.canvas),canvas,.09*dt)
	var sheet:=clampf((wind_angle-.48)/2.58,0.,1.)
	s.trim=move_toward(s.trim,sheet,dt*.16)
	for other in ships:
		if other.get("uid",-1)==i or not other.has("at"):continue
		var relative:Vector2=a.world.near_to(other.at,s.at)-s.at
		var along:=relative.dot(forward)
		if along>0. and along<length*2.2 and absf(relative.cross(forward))<FLEET.BEAM[s.type]*1.8 and (i>int(other.get("uid",0)) or other.get("phase","sea")!="sea"):
			s.canvas=minf(s.canvas,canvas*smoothstep(length*.75,length*2.2,along))
			break
	s.speed=RESPONSE.speed_step(s.type,s.speed,air.length(),pressure,s.canvas,maxf(.06,1.-1.55*absf(s.trim-sheet)),fill,dt)
	if remain<20.:
		s.speed=minf(s.speed,sqrt(.28*remain))*maxf(.05,cos(angle_difference(s.bow,target_bow)))
	# Integrate the bow vector in open water. Never relocate the hull by a lane
	# tangent's perpendicular offset when the tangent changes at a waypoint.
	var step:=forward*minf(float(s.speed)*dt,remain)
	var change:Vector2=step+s.rem
	var pos:Vector2=s.at+change
	s.rem=change-(pos-s.at)
	if s.width<80. and a.height_at(pos)>=-.64:
		s.side=-s.side;s.rem=Vector2.ZERO;s.speed*=.5
		return
	s.at=pos
	var lead:float=(pos-center).dot(tangent)
	s.distance=clampf(d+clampf(lead,-.45*dt,6.*dt),start,maxf(limit,d))

func assign(s:Dictionary):
	var boat=pool[s.type].pop_back()
	boat.set_meta("encounter_glow",0.)
	if boat.has_meta("wick_extinction"):boat.remove_meta("wick_extinction")
	if boat.has_meta("wick_daylight"):boat.remove_meta("wick_daylight")
	visuals[s.uid]=boat
	YARDS.reflag(boat,s.get("builder",YARDS.CLASSIC[s.type]))
	boat.process_mode=Node.PROCESS_MODE_INHERIT

var deckhands:Array=[]
func crew(boat,distance:float,t:float,viewer:Vector3):
	if distance>115.:
		for hand in deckhands:
			if hand.get_parent()==boat:hand.reparent(self,false);hand.hide()
		return
	var places:=[]
	for hand in deckhands:
		if hand.get_parent()==boat:places.append(hand)
	if distance<90. and places.size()<2:
		var hand
		for available in deckhands:
			if available.get_parent()==self:hand=available;break
		if hand==null and deckhands.size()<4:
			hand=preload("res://characters/harbor_actor.gd").new()
			add_child(hand);hand.configure("porter","crew",float(deckhands.size())+.7);deckhands.append(hand)
		if hand!=null:
			hand.reparent(boat,false);hand.show();places.append(hand)
	for i in places.size():
		var hand=places[i]
		var k:int=boat.kind
		var lookout:=posmod(floori(t/90.)+k,3)
		var point:=Vector3(.13,boat.deck_height(),FLEET.LENGTH[k]*.26) if i==0 else Vector3(FLEET.BEAM[k]*.16,boat.deck_height(),-FLEET.LENGTH[k]*(.23 if lookout==1 else .06))
		if hand.get_meta("hull_id",-1)!=boat.get_instance_id():hand.position=point;hand.set_meta("hull_id",boat.get_instance_id())
		hand.position=hand.position.move_toward(point,.16)
		hand.rotation.y=PI if i==0 else (PI*.63 if lookout==2 else PI)
		hand.activity="Helm" if i==0 else ["Deck watch","Bow lookout","Tend sheets"][lookout]
		hand.update_actor(t,viewer)

func update(step:float,p:Vector2,clock:float,world,w:float):
	for j in range(ships.size()-1,-1,-1):
		var s:Dictionary=ships[j]
		var i:int=s.uid
		s.pending=float(s.get("pending",0.))+step
		if s.pending<.085+float(i%4)*.008 and visuals[i].visible:continue
		var dt:float=s.pending
		var lane:=track(s)
		var air:=local_wind(i,a.world.wrap(s.at),clock)
		if s.pending>0.:
			var left:float=s.pending
			while left>.000001:
				var sub:=minf(left,1.5)
				move_merchant(s,lane,i,air,sub)
				left-=sub
			s.pending=0.
			s.s=s.distance*a.length_between(s.a,s.b)/lane.length
		var point:Vector2=a.world.near_to(s.at,p)
		var forward:=Vector2.from_angle(s.bow)
		s.away=float(s.away)+dt if point.distance_to(p)>KEEP else 0.
		if s.away>=GRACE:
			for port in [int(s.a),int(s.b)]:
				if claims.get(port,-1)==i:claims.erase(port)
			recycle(i);refund(s);ships.remove_at(j)
			continue
		var boat=visuals[i]
		var previous:Transform3D=boat.transform
		var bob:=.55 if s.phase=="berthed" else 1.
		boat.position=Vector3(point.x,world.wave(point,clock,w)*bob,point.y)
		boat.rotation_order=EULER_ORDER_YXZ
		boat.rotation=Vector3(.013*sin(clock+i)*bob,-atan2(forward.x,-forward.y),.025*sin(clock*.71+i)*bob)
		if boat.visible and dt>0. and dt<.4 and previous.origin.distance_to(boat.position)<3.:
			motion[i]=[previous,boat.transform,0.]
		else:motion.erase(i)
		if not boat.visible:boat.show()
		crew(boat,point.distance_to(p),clock,to_global(Vector3(p.x,2.,p.y)))
		var local_weather:Dictionary={}
		if world is Node and "atmosphere" in world:
			local_weather=world.atmosphere.local_weather
		# Ships beyond the retention radius can retire at any time after their grace period.
		# Fade their wicks before the pool recycles the hull, including slow or stationary encounters.
		var edge:float=1.-smoothstep(GRACE-15.,GRACE,float(s.away))
		var glow:=move_toward(float(boat.get_meta("encounter_glow",0.)),edge,dt*.5)
		boat.set_meta("encounter_glow",glow)
		update_lanterns(boat,weather.sky(point,clock).sun.y,clock,local_weather,glow,dt)
		var incoming:Vector2=-air+forward*float(s.speed)
		preload("res://world/yards.gd").fly(boat,forward.angle_to(incoming),incoming.length(),dt)
		boat.animate(dt,s.trim,forward.angle_to(incoming),s.canvas,clock)
		for span in 2:
			var rope=boat.get_node("Moor%d"%span)
			rope.visible=s.phase in ["berthed","warp_in","warp_out"]
			if not rope.visible:continue
			var post:Array=berth(s,lane,s.phase!="warp_in").post
			var local_post:Vector2=a.world.near_to(Vector2(post[0],post[1]),point)
			var b:Vector3=boat.transform.affine_inverse()*Vector3(local_post.x,1.53,local_post.y)
			var start:=Vector3(signf(b.x)*FLEET.BEAM[s.type]*.36,boat.deck_height()+.2,FLEET.LENGTH[s.type]*(.23 if span else -.24))
			rope.position=(start+b)*.5
			rope.basis=Basis(Quaternion(Vector3.UP,(b-start).normalized())).scaled_local(Vector3(1.,b.distance_to(start),1.))

func landing(id:int,hull:int)->Dictionary:
	if id<49:
		for key in services:
			var ids=key.get_slice("/",0).split("-")
			if int(ids[1])>=49 or id not in [int(ids[0]),int(ids[1])]:continue
			var route:Dictionary=services[key]
			var leg={"a":id,"b":int(ids[1]) if id==int(ids[0]) else int(ids[0])}
			var dock=berth(leg,route,true).duplicate()
			dock.path=PackedVector2Array([position_on(leg,route,0.),position_on(leg,route,float(dock.warp))])
			return dock
	var width:float=FLEET.BEAM[hull]
	var start:Vector2=a.at(id,Vector2(15.,43.6-width*.5))
	var end:Vector2=a.at(id,Vector2(72.,43.6-width*.5))
	var post:Vector2=a.at(id,Vector2(13.,44.3))
	return {"warp":start.distance_to(end),"post":[post.x,post.y],"path":PackedVector2Array([start,end])}

func world_track(lo:int,hi:int,hull:int)->Dictionary:
	var origin=landing(lo,hull)
	var target=landing(hi,hull)
	var path:PackedVector2Array=a.route(lo,hi)
	var front:PackedVector2Array=origin.path
	var back:PackedVector2Array=target.path
	var first:=0
	var last:=path.size()-1
	while first<last and path[first].distance_to(front[-1])<240. and a.world.small_clear(front[-1],path[first+1],a):first+=1
	var q:Vector2=a.world.near_to(back[-1],path[-1])
	while last>=first and last>0 and path[last].distance_to(q)<240. and a.world.small_clear(q,path[last-1] if last>first else front[-1],a):last-=1
	var pts=front.duplicate()
	for i in range(first,last+1):pts.append(path[i])
	pts.append(q);pts.append(a.world.near_to(back[0],q))
	var lengths:=PackedFloat64Array([0.])
	for i in range(1,pts.size()):lengths.append(lengths[-1]+pts[i-1].distance_to(pts[i]))
	return {"points":pts,"lengths":lengths,"length":lengths[-1],"ends":[origin,target]}

func build_model(kind:int)->Node3D:
	var model=preload("res://fleet.gd").new()
	model.build(kind,false);model.hide();model.process_mode=Node.PROCESS_MODE_DISABLED;add_child(model)
	var yards=preload("res://world/yards.gd")
	yards.fit_ensign(model,yards.CLASSIC[kind])
	var lamp:=Lanterns.new()
	lamp.name="SternLight";lamp.use_working_light()
	model.add_child(lamp)
	# Attachment heights sampled on the rendered traffic hulls at the two deck positions.
	var stern_deck:float=[1.1333, 0.8487, 1.2287, 4.4386, 5.5371, 6.5671, 5.3491][kind]
	var bow_deck:float=[1.1136, 0.8036, 1.1836, 2.276, 2.5574, 3.1228, 2.7505][kind]
	var stern_base:=Vector3(float(model.BEAM[kind])*(.075 if kind>=3 else .05),stern_deck,float(model.LENGTH[kind])*.39)
	var bow_base:=Vector3(float(model.BEAM[kind])*.05,bow_deck,-float(model.LENGTH[kind])*.36)
	var fixture_style:String=["","","","french","dutch","spanish",""][kind]
	var wick:=mount_lantern(lamp,stern_base,.25 if kind<3 else .54,fixture_style)
	var bow:=mount_lantern(lamp,bow_base,.18 if kind<3 else .34,fixture_style)
	var glint:=MeshInstance3D.new()
	glint.name="DistantWick"
	glint.mesh=QuadMesh.new()
	glint.material_override=distant_material.duplicate()
	glint.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glint.extra_cull_margin=3.
	glint.position=wick
	lamp.add_child(glint)
	var bow_glint:=glint.duplicate() as MeshInstance3D
	bow_glint.material_override=glint.material_override
	bow_glint.name="BowWick"
	bow_glint.position=bow
	lamp.add_child(bow_glint)
	for span in 2:
		var rope:=MeshInstance3D.new()
		var cord:=CylinderMesh.new();cord.height=1.;cord.top_radius=.027;cord.bottom_radius=.027;cord.radial_segments=6;cord.rings=1
		var hemp:=StandardMaterial3D.new();hemp.albedo_color=Color("#836445");cord.material=hemp
		rope.mesh=cord;rope.name="Moor%d"%span;model.add_child(rope)
		rope.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return model


func mount_lantern(lamp,base:Vector3,height:float,style:String)->Vector3:
	var timber:=MeshInstance3D.new()
	var block:=BoxMesh.new()
	block.size=Vector3(.19,height,.20)
	var finish:=StandardMaterial3D.new()
	finish.albedo_texture=preload("res://assets/wood.jpg")
	finish.albedo_color=Color("#70503b")
	block.material=finish
	timber.mesh=block
	timber.position=base+Vector3.UP*height*.5
	lamp.add_child(timber)
	var burner:=base+Vector3.UP*(height+.115)
	lamp.fixture(burner-lamp.BURNER,0.,"portable",style)
	return burner

func update_lanterns(boat:Node3D,sun_height:float,clock:float,reading:Dictionary,encounter:float=1.,elapsed:float=-1.):
	var visibility:=maxf(15.,float(reading.get("visibility_m",60000.)))
	var fog:=smoothstep(.30,.72,float(reading.get("fog",0.)))
	var obscured:=maxf(fog,1.-smoothstep(1400.,3300.,visibility))
	var effective_sun:=minf(sun_height,lerpf(sun_height,-.075,obscured))
	var fade:=1. if elapsed<0. else 1.-exp(-elapsed/2.)
	var extinction:=lerpf(float(boat.get_meta("wick_extinction",1./visibility)),1./visibility,fade)
	effective_sun=lerpf(float(boat.get_meta("wick_daylight",effective_sun)),effective_sun,fade)
	boat.set_meta("wick_extinction",extinction)
	boat.set_meta("wick_daylight",effective_sun)
	var fixture=boat.get_node("SternLight")
	fixture.illumination(effective_sun,clock)
	var stern:MeshInstance3D=fixture.get_node("DistantWick")
	var bow:MeshInstance3D=fixture.get_node("BowWick")
	stern.visible=effective_sun<.06
	bow.visible=stern.visible
	var material:ShaderMaterial=stern.material_override
	material.set_shader_parameter("visibility_metres",1./extinction)
	material.set_shader_parameter("brightness",encounter*(1.-smoothstep(-.018,.06,effective_sun)))
