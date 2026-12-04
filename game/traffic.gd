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
var tracks := {}
var wind_cache := {}
const Lanterns=preload("res://weather/lanterns.gd")

func setup(atlas, e):
	a = atlas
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
	complete_fleet()

func complete_fleet():
	var schedules:=LANES+ATLANTIC
	for i in range(ships.size(),schedules.size()):
		var pair=schedules[i]
		var phase:=fmod(.12+i*.361,1.)
		if i>=LANES.size() and i<LANES.size()+6:
			phase=float((i-LANES.size())/2)/3.+(.08 if i%2==0 else .18)
		if i>=LANES.size()+11:phase=[.28,.43,.63,.93][i-LANES.size()-11]
		ships.append({"a":pair[0],"b":pair[1],"s":a.length_between(pair[0],pair[1])*phase,
			"wait":0.,"type":i%7 if i<LANES.size() else [2,3,4,2,5,3,0,2,3,2,4,2,3,4,2][i-LANES.size()],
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
	s.a=s.b;s.b=old;s.s=0.;s.wait=35.+(i%4)*9.;s.n=0;s.g=""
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
		var beating:=angle<deg_to_rad(49.)
		var sail_angle:=maxf(angle,deg_to_rad(49.))
		var drive:=lerpf(.42,.68,sin(sail_angle))*minf(air.length(),14.)
		var speed:=minf(drive,2.8+.28*int(s.type))*(1.-.015*int(s.n))
		var course_speed:=speed*(.60 if beating else 1.)
		var forward:=tangent
		if beating:
			# Each wet corridor includes a lateral margin for short tacks.
			var travelled_m:=fraction*float(lane.length)
			var lane_m:=fposmod(travelled_m+i*17.,72.)
			var cross:=absf(lane_m-36.)-18.
			var margin:=smoothstep(2400.,3400.,minf(fraction,1.-fraction)*float(lane.length))
			point+=tangent.orthogonal()*cross*margin
			forward=(tangent+tangent.orthogonal()*(-1. if lane_m<36. else 1.)).normalized()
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
		boat.position=Vector3(point.x,world.wave(point,clock,w),point.y)
		boat.rotation=Vector3(.018*sin(clock+i),-atan2(forward.x,-forward.y),.034*sin(clock*.71+i))
		var stern=boat.get_node("SternLight")
		var sun_height:float=weather.sky(point,clock).sun.y
		stern.illumination(sun_height,clock)
		stern.get_node("DistantWick").visible=sun_height<-.055
		stern.get_node("BowWick").visible=sun_height<-.055
		var incoming:Vector2=-air+forward*(0. if s.wait>0 else speed)
		boat.animate(dt,.55,angle_difference(atan2(forward.x,-forward.y),atan2(incoming.x,-incoming.y)),.19 if s.wait>0 else .88,clock)
