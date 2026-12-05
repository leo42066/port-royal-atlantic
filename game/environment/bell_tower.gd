extends Node3D

const MODELS=[preload("res://environment/christ-church.glb"),preload("res://environment/first-trinity.glb"),preload("res://environment/old-north.glb")]
const FAMILIES=["philadelphia","new-york","boston"]
const BELL=preload("res://environment/church-bell.glb")
var family:String
var bells:Array[Dictionary]=[]
var order:Array[int]=[]
var next_strike:float
var interval:float
var last_time:=-INF
var strikes_played:=0
var pealing:=false

func construct(id:int):
	var idx:=id-13
	family=FAMILIES[idx]
	var structure:Node3D=MODELS[idx].instantiate()
	add_child(structure);preload("res://environment/surface.gd").dress(structure)
	var count:=3 if id==14 else 8
	for i in count:
		var frame:Node3D=BELL.instantiate()
		add_child(frame)
		var row_count:=2 if count>3 else 1
		frame.position=Vector3((i%4-1.5)*.93,[16.,11.7,14.5][idx],[14.6,12.1,13.4][idx]+(floori(i/4.)-(row_count-1)*.5)*1.20)
		frame.scale=Vector3.ONE*lerpf(.78,.48,i/float(count))
		var player:=AudioStreamPlayer3D.new()
		player.stream=load("res://environment/sounds/%s-%d.wav"%[family,i])
		player.unit_size=55.;player.max_distance=1375.;player.attenuation_filter_cutoff_hz=4900.
		player.max_polyphony=3;frame.add_child(player)
		bells.append({"bell":frame.find_child("Bell",true,false),"clapper":frame.find_child("Clapper",true,false),"player":player,"hit":-INF})
	if id==15:
		var signal_lamps=preload("res://weather/lanterns.gd").new()
		add_child(signal_lamps)
		for x in [-.55,.55]:signal_lamps.deck_fixture(Vector3(x,15.3,15.9))
		signal_lamps.name="SignalLanterns"

func clear_events():
	order.clear()
	for b in bells:
		b.player.stop();b.hit=-INF

func tick(t:float,enabled:bool,gain:float,bus:StringName,solar:float,civil_offset:=50976.):
	var city_time:=t+civil_offset
	var hour:=floori(city_time/3600.)
	var second:=fposmod(city_time,3600.)
	if has_node("SignalLanterns"):get_node("SignalLanterns").illumination(solar,t)
	if not enabled or last_time>t or t-last_time>3.:
		clear_events()
	elif floori((last_time+civil_offset)/3600.)!=hour and second<3.0:
		order.clear()
		# Day zero is Monday in the voyage calendar.
		pealing=posmod(floori(city_time/86400.),7)==6 and posmod(hour,24)==10
		interval=.84 if pealing else 2.75
		if pealing:
			for row in 6:
				for n in bells.size():order.append(posmod(bells.size()-1-n+(row%3),bells.size()))
			if bells.size()==3:
				for row in 7:
					for n in 3:order.append(posmod(2-n+row,3))
		else:
			for n in posmod(hour-1,12)+1:order.append(0)
		next_strike=t
	last_time=t
	if not order.is_empty() and t>=next_strike:
		var id:int=order.pop_front()
		bells[id].hit=t
		if gain>0.:
			bells[id].player.bus=bus;bells[id].player.volume_linear=gain*.83;bells[id].player.play()
		next_strike+=interval;strikes_played+=1
	for b in bells:
		if b.player.playing:b.player.volume_linear=gain*.83
		var age:float=t-float(b.hit)
		if age<0. or age>3.:
			b.bell.rotation.x=0.;b.clapper.rotation.x=0.
		else:
			b.bell.rotation.x=.61*cos(age*7.)*exp(-age*1.9)
			b.clapper.rotation.x=-.59*cos(age*9.1)*exp(-age*1.7)
