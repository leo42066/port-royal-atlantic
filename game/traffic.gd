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
	a = atlas
	survey.select(0,atlas.origins)
	expanded_survey.select(17,atlas.origins)
	econ = e
	wind_cache.clear()
	distant_material.shader=preload("res://environment/distant-wick.gdshader")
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
	complete_fleet()

func complete_fleet():
	var schedules:=LANES+ATLANTIC+EXTRA+AMERICAS
	for i in range(ships.size(),schedules.size()):
		var pair=schedules[i]
		var phase:=fmod(.12+i*.361,1.)
		if i>=LANES.size() and i<LANES.size()+6:
			phase=float((i-LANES.size())/2)/3.+(.08 if i%2==0 else .18)
		if i>=LANES.size()+11 and i<37:phase=[.28,.43,.63,.93][i-LANES.size()-11]
		ships.append({"a":pair[0],"b":pair[1],"s":a.length_between(pair[0],pair[1])*phase,
			"wait":0.,"type":i%7 if i<LANES.size() or i>=37 else [2,3,4,2,5,3,0,2,3,2,4,2,3,4,2][i-LANES.size()],
			"g":"","n":0})
		if i>=LANES.size():cargo(ships.back())

func cargo(s):
	for g in econ.stocks[s.a]:
		var n = mini(3, mini(econ.need(s.b, g), int(econ.stocks[s.a][g])))
		if n > 0:
			var k = str(s.b) + "/" + str(g); econ.inbound[k] = int(econ.inbound.get(k, 0)) + n
			econ.stocks[s.a][g] -= n; s.g = g; s.n = n; return
func track(s:Dictionary)->Dictionary:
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
	s.offset=0.;s.slope=0.;s.speed=0.;s.erase("check_at");s.a=s.b;s.b=old;s.s=0.;s.wait=35.+(i%4)*9.;s.n=0;s.g=""
	cargo(s)

func update(dt:float,p:Vector2,clock:float,world,w:float):
	for i in ships.size():
		var s:Dictionary=ships[i]
		var lane:=track(s)
		var length:float=a.length_between(s.a,s.b)
		var fraction:=clampf(float(s.s)/length,0.,1.)
		var point:=station(s,lane,fraction)
		# Tangent sampled in the direction of travel on both outbound and return legs.
		var tangent:=station(s,lane,minf(1.,fraction+12./lane.length))-station(s,lane,maxf(0.,fraction-12./lane.length))
		tangent=tangent.normalized()
		var air:Vector2
		if weather:
			if not wind_cache.has(i) or absf(clock-wind_cache[i][0])>10.+i%7:
				wind_cache[i]=[clock,weather.conditions(point,clock).flow]
			air=wind_cache[i][1]
		else:
			air=-Vector2(sin(world.wind_bearing),-cos(world.wind_bearing))*float(world.wind_speed_mps)
		var upwind:=-air.normalized()
		var angle:=absf(tangent.angle_to(upwind))
		var normal:=tangent.orthogonal()
		if not s.has("check_at") or point.distance_to(s.check_at)>24.:
			var navi=expanded_survey if maxi(s.a,s.b)>=17 else survey
			var width:=0.
			for step in range(1,7):
				var safe:=true
				for ahead in [0.,60.,120.]:
					var center:Vector2=point+tangent*float(ahead)
					for side in [-1,1]:
						if navi.direction(navi.cell(center+normal*(step*16.*int(side))))==255:safe=false
				if not safe:break
				width=step*16.
			s.width=width;s.check_at=point
		var width:float=minf(float(s.width),minf(fraction,1.-fraction)*float(lane.length)*.20)
		var off:float=s.get("offset",0.)
		var side:int=s.get("side",1)
		if off*side>=maxf(2.,width-12.):side=-side
		s.side=side
		var order:=clampf(-off/38.,-.72,.72)
		if angle<.80 and width>=16.:
			var wind_side:=atan2(upwind.dot(normal),upwind.dot(tangent))
			order=tan(clampf(wind_side+side*.85,-1.23,1.23))
		var rudder:=move_toward(atan(float(s.get("slope",0.))),atan(order),dt*(.15-.009*int(s.type)))
		var forward:=(tangent*cos(rudder)+normal*sin(rudder)).normalized()
		var wind_angle:=absf(forward.angle_to(upwind))
		var power:=smoothstep(.24,.95,wind_angle)*(.42+.13*sin(wind_angle))
		# Short confined approaches are warped in at walking speed.
		if width<16.:power=maxf(.16,power)
		var limit:float=[2.9,2.1,3.1,3.4,3.2,3.65,3.5][s.type]
		var canvas:=clampf(8./maxf(8.,air.length()),.4,1.)
		var speed:=move_toward(float(s.get("speed",0.)),minf(limit,power*air.length()*canvas)*(1.-.017*int(s.n)),dt*.055)
		s.speed=speed;s.slope=tan(rudder)
		var course_speed:=speed*cos(rudder)
		point+=normal*off
		s.offset=off+speed*sin(rudder)*dt if s.wait<=0. else off
		if s.wait>0:s.wait=maxf(0.,s.wait-dt)
		else:
			s.s+=dt*course_speed*length/float(lane.length)
			if s.s>=length:arrive(s,i)
		if point.distance_squared_to(p)>1050.*1050.:
			if visuals.has(i):
				visuals[i].queue_free()
				visuals.erase(i)
			continue
		if not visuals.has(i):
			var model=preload("res://fleet.gd").new()
			model.build(s.type,false);add_child(model);visuals[i]=model
			var lamp:=Lanterns.new()
			lamp.name="SternLight"
			model.add_child(lamp)
			var rise:float=[.96,1.,1.7,3.45,3.8,5.6,4.7][s.type]
			var wick:=Vector3(0,model.deck_height()+rise,model.LENGTH[s.type]*.43)
			lamp.candle_fixture(wick)
			var bow:=Vector3(0,model.deck_height()+.94,-model.LENGTH[s.type]*.36)
			lamp.candle_fixture(bow)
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
		var boat=visuals[i]
		var previous:Transform3D=boat.transform
		if motion.has(i) and dt>0. and dt<.4:
			var prev:Transform3D=motion[i][1]
			var travel:=point-Vector2(prev.origin.x,prev.origin.z)
			if travel.length()>.075 and travel.length()<dt*5.:forward=travel.normalized()
		boat.position=Vector3(point.x,world.wave(point,clock,w),point.y)
		boat.rotation=Vector3(.018*sin(clock+i),-atan2(forward.x,-forward.y),.034*sin(clock*.71+i))
		if dt>0. and dt<.4 and previous.origin.distance_to(boat.position)<3.:
			motion[i]=[previous,boat.transform,0.]
		else:motion.erase(i)
		var stern=boat.get_node("SternLight")
		var sun_height:float=weather.sky(point,clock).sun.y
		stern.illumination(sun_height,clock)
		stern.get_node("DistantWick").visible=sun_height<-.055
		stern.get_node("BowWick").visible=sun_height<-.055
		var incoming:Vector2=-air+forward*(0. if s.wait>0 else speed)
		boat.animate(dt,clampf((absf(forward.angle_to(incoming))-.48)/2.58,0.,1.),angle_difference(atan2(forward.x,-forward.y),atan2(incoming.x,-incoming.y)),.19 if s.wait>0 else canvas,clock)
