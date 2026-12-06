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
var outside:={}
var claims:={}
const SHOW:=1750.
const KEEP:=2100.
const GRACE:=100.
const FLEET=preload("res://fleet.gd")
const RESPONSE=preload("res://sail_response.gd")
var cursor:=0
var timeline:=0.
var visited:=PackedFloat64Array()
var claims_ready:=false
var wind_budget:=-1
func schedule(dt:float,p:Vector2,clock:float,world,w:float):
	var size:=ships.size()
	if size==0:return
	if visited.size()!=size:
		visited.resize(size);visited.fill(timeline);cursor=0
	timeline+=dt
	var count:=clampi(ceili(size*maxf(dt,1./144.)/.12),1,size)
	wind_budget=maxi(1,ceili(size*dt/8.))
	update(dt,p,clock,world,w,cursor,count)
	wind_budget=-1
	cursor=(cursor+count)%size
func reset_views():
	visited.clear();claims_ready=false
	for n in visuals.values():n.queue_free()
	visuals.clear();outside.clear();motion.clear();wind_cache.clear();claims.clear()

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
	complete_fleet()

func complete_fleet():
	var schedules:=LANES+ATLANTIC+EXTRA+AMERICAS+global_pairs
	for i in range(ships.size(),schedules.size()):
		var pair=schedules[i]
		var phase:=fmod(.12+i*.361,1.)
		if i>=LANES.size() and i<LANES.size()+6:
			phase=float((i-LANES.size())/2)/3.+(.08 if i%2==0 else .18)
		if i>=LANES.size()+11 and i<37:phase=[.28,.43,.63,.93][i-LANES.size()-11]
		ships.append({"a":pair[0],"b":pair[1],"s":a.length_between(pair[0],pair[1])*phase,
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
				ships.back()["builder"]=nearest
				ships.back()["type"]=yards.stock(nearest)[(i/2)%2]
		if i in [0,1] or i%9==6:ships.back()["depart_after"]=85.+float((i*19)%120)
		if i>=LANES.size():cargo(ships.back())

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

func local_wind(i:int,at:Vector2,time:float,nearby:bool)->Vector2:
	if not wind_cache.has(i) or abs(time-float(wind_cache[i][0]))>(1.1 if nearby else 10.+fposmod(float(i)*2.718,7.)):
		if not nearby and wind_budget==0 and wind_cache.has(i):return wind_cache[i][1]
		if wind_budget>0 and not nearby:wind_budget-=1
		wind_cache[i]=[time,weather.conditions(at,time).flow]
	return wind_cache[i][1]

func move_merchant(s:Dictionary,lane:Dictionary,i:int,air:Vector2,dt:float):
	var d:float=s.distance
	var start:float=berth(s,lane,true).warp
	var stop:float=lane.length-float(berth(s,lane,false).warp)
	var length:float=FLEET.LENGTH[s.type]
	var turn_factor:float=[1.,1.,1.,1.,.86,.76,1.14][s.type]
	var rate:float=(.074+.245*clampf(s.speed/2.9,0.,1.))*sqrt(10.5/length)*turn_factor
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
	var pilot:bool=remain<55. or d-start<35.
	if not pilot and absf(tangent.angle_to(upwind))<.89:
		var order:=tangent.angle_to(upwind)+side*1.03
		target_bow=tangent.angle()+order
	elif not pilot and absf(angle_difference(target_bow,upwind.angle()))<.91:
		target_bow=upwind.angle()+signf(upwind.angle_to(tangent))*.94
	s.bow=rotate_toward(s.bow,target_bow,rate*dt)
	var forward:=Vector2.from_angle(s.bow)
	var wind_angle:=absf(forward.angle_to(-air+forward*float(s.speed)))
	var true_angle:=absf(forward.angle_to(upwind))
	var pressure:=RESPONSE.drive(int(s.type)==0,wind_angle,true_angle)
	var canvas:=clampf(.69*7./maxf(7.,air.length()),.38,.69)
	canvas*=smoothstep(0.,64.,remain)
	s.canvas=move_toward(float(s.canvas),canvas,.09*dt)
	var sheet:=clampf((wind_angle-.48)/2.58,0.,1.)
	s.trim=move_toward(s.trim,sheet,dt*.16)
	var target:=RESPONSE.target(length,air.length(),pressure,s.canvas,maxf(.06,1.-1.55*absf(s.trim-sheet)),.035*s.n)
	target*=float([1.,1.,1.,1.,.93,.96,1.085][s.type])
	if pilot:target=maxf(.83,target)
	var inertia:float=[1.,1.,1.,1.,1.22,1.39,.84][s.type]
	s.speed=lerpf(float(s.speed),target,1.-exp(-dt/((7.+length*.19)*inertia)))
	if remain<20.:
		s.speed=minf(s.speed,sqrt(.28*remain))*maxf(.05,cos(angle_difference(s.bow,target_bow)))
	# Integrate the bow vector in open water. Never relocate the hull by a lane
	# tangent's perpendicular offset when the tangent changes at a waypoint.
	var step:=forward*minf(float(s.speed)*dt,remain)
	var change:Vector2=step+s.rem
	var pos:Vector2=s.at+change
	s.rem=change-(pos-s.at)
	s.at=pos
	var lead:float=(pos-center).dot(tangent)
	s.distance=clampf(d+clampf(lead,-.45*dt,6.*dt),start,maxf(limit,d))

func retain(i:int,dist:float,dt:float)->bool:
	if dist<=KEEP:outside.erase(i)
	elif visuals.has(i):outside[i]=float(outside.get(i,0.))+dt
	return dist<=SHOW or (visuals.has(i) and float(outside.get(i,0))<GRACE)

func update(dt:float,p:Vector2,clock:float,world,w:float,first:=0,count:=-1):
	if not claims_ready or count<0 and claims.is_empty():
		claims_ready=true
		for j in ships.size():
			var previous:Dictionary=ships[j]
			if previous.get("phase","") in ["berthed","warp_out","turn_out"]:claims[int(previous.a)]=j
			elif previous.get("phase","") in ["turn_in","warp_in"]:claims[int(previous.b)]=j
	for j in (ships.size() if count<0 else count):
		var i:int=(first+j)%ships.size()
		if count>=0:
			dt=timeline-visited[i];visited[i]=timeline
		var s:Dictionary=ships[i]
		var lane:=track(s)
		if not lane.has("ends"):continue
		if not s.has("distance"):
			prepare(s,lane)
			if s.has("depart_after"):
				if not claims.has(int(s.a)):
					claims[int(s.a)]=i
					s.distance=0.;s.phase="berthed";s.canvas=0.;s.wait=float(s.depart_after)
					s.at=position_on(s,lane,0.);s.bow=(s.at-position_on(s,lane,3.)).angle()
				s.erase("depart_after")
		var nearby:bool=a.world.near_to(s.at,p).distance_to(p)<SHOW
		var air:=local_wind(i,a.world.wrap(s.at),clock,nearby)
		s.pending=float(s.get("pending",0.))+dt
		if nearby or float(s.pending)>.8+fposmod(float(i)*.1618,.35):
			var left:float=s.pending
			while left>.000001:
				var sub:=minf(left,1.5)
				move_merchant(s,lane,i,air,sub)
				left-=sub
			s.pending=0.
			s.s=s.distance*a.length_between(s.a,s.b)/lane.length
		var point:Vector2=a.world.near_to(s.at,p)
		var forward:=Vector2.from_angle(s.bow)
		if not retain(i,point.distance_to(p),dt):
			if visuals.has(i):
				visuals[i].queue_free();visuals.erase(i);motion.erase(i);outside.erase(i)
			continue
		if not visuals.has(i):
			var model=preload("res://fleet.gd").new()
			model.build(s.type,false);add_child(model);visuals[i]=model
			var yards=preload("res://world/yards.gd")
			yards.fit_ensign(model,s.get("builder",yards.CLASSIC[s.type]))
			var lamp:=Lanterns.new()
			lamp.name="SternLight";lamp.use_working_light()
			model.add_child(lamp)
			var rise:float=[1.20,1.05,2.10,5.15,5.35,6.75,5.40][s.type]
			var wick:=Vector3(0,model.deck_height()+rise,model.LENGTH[s.type]*.43)
			lamp.candle_fixture(wick)
			var bow:=Vector3(0,model.deck_height()+float([1.,1.,1.4,2.25,2.65,3.40,2.8][s.type]),-model.LENGTH[s.type]*.36)
			lamp.candle_fixture(bow)
			for head:Vector3 in [wick,bow]:
				var standard:=MeshInstance3D.new()
				var iron:=CylinderMesh.new()
				iron.height=head.y-.22;iron.top_radius=.024;iron.bottom_radius=.048;iron.radial_segments=8;iron.rings=0
				var finish:=StandardMaterial3D.new();finish.albedo_color=Color("#473421");iron.material=finish
				standard.mesh=iron;lamp.add_child(standard);standard.position=Vector3(head.x,iron.height*.5,head.z)
			var glint:=MeshInstance3D.new()
			glint.name="DistantWick"
			glint.mesh=QuadMesh.new()
			glint.material_override=distant_material
			glint.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			glint.extra_cull_margin=3.
			glint.position=wick
			lamp.add_child(glint)
			var bow_glint:=glint.duplicate() as MeshInstance3D
			bow_glint.name="BowWick"
			bow_glint.position=bow
			lamp.add_child(bow_glint)
			for span in 2:
				var rope:=MeshInstance3D.new()
				var cord:=CylinderMesh.new();cord.height=1.;cord.top_radius=.027;cord.bottom_radius=.027;cord.radial_segments=6;cord.rings=1
				var hemp:=StandardMaterial3D.new();hemp.albedo_color=Color("#836445");cord.material=hemp
				rope.mesh=cord;rope.name="Moor%d"%span;model.add_child(rope)
				rope.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var boat=visuals[i]
		var previous:Transform3D=boat.transform
		var bob:=.55 if s.phase=="berthed" else 1.
		boat.position=Vector3(point.x,world.wave(point,clock,w)*bob,point.y)
		boat.rotation_order=EULER_ORDER_YXZ
		boat.rotation=Vector3(.013*sin(clock+i)*bob,-atan2(forward.x,-forward.y),.025*sin(clock*.71+i)*bob)
		if dt>0. and dt<.4 and previous.origin.distance_to(boat.position)<3.:
			motion[i]=[previous,boat.transform,0.]
		else:motion.erase(i)
		var stern=boat.get_node("SternLight")
		var sun_height:float=weather.sky(point,clock).sun.y
		stern.illumination(sun_height,clock)
		for key in ["DistantWick","BowWick"]:
			var light=stern.get_node(key)
			light.visible=sun_height<.06
			light.set_instance_shader_parameter("brightness",1.-smoothstep(-.018,.06,sun_height))
		var incoming:Vector2=-air+forward*float(s.speed)
		preload("res://world/yards.gd").fly(boat,forward.angle_to(incoming),incoming.length(),dt)
		boat.animate(dt,s.trim,forward.angle_to(incoming),s.canvas,clock)
		for span in 2:
			var rope=boat.get_node("Moor%d"%span)
			rope.visible=s.phase in ["berthed","warp_in","warp_out"]
			if not rope.visible:continue
			var post:Array=berth(s,lane,s.phase!="warp_in").post
			var b:Vector3=boat.transform.affine_inverse()*Vector3(post[0],1.53,post[1])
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
