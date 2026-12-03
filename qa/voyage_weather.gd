extends SceneTree

# Use a disposable user profile. An accelerated clock here represents test samples.
var game
var failures := 0

func _initialize():
	call_deferred("run")

func check(ok:bool, label:String):
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

func run():
	game=load("res://voyage.tscn").instantiate()
	root.add_child(game)
	game.new_game(5)
	game.set_process(false)
	game.set_physics_process(false)
	var air=game.weather
	var sky=game.ocean.atmosphere
	var jamestown:int=-1
	for i in game.atlas.ports.size():
		if game.atlas.ports[i].name=="Jamestown":jamestown=i
	check(jamestown>=0,"Jamestown chart anchor")
	var start:Vector2=game.atlas.ports[5].p
	var end:Vector2=game.atlas.ports[jamestown].p
	var station:=start.lerp(end,.75)
	game.p=station
	game.ashore=false
	game.tied=false
	game.seed_weather=6
	air.configure(6)
	var previous:=preload("res://marine_weather.gd").new()
	previous.configure(6)
	var longest:=[0,0]
	var streak:=[0,0]
	var minimum:=[INF,INF]
	for minute in 510:
		var t:=minute*60.
		var wind:=[previous.conditions(station,t).speed_mps,air.conditions(station,t).speed_mps]
		for i in 2:
			var knots:float=wind[i]*1.943844
			minimum[i]=minf(minimum[i],knots)
			streak[i]=streak[i]+1 if knots<=2. else 0
			longest[i]=maxi(longest[i],streak[i])
	print("Wind station chart=",station," geography=",ForgeVoyageMap.geographic(air.chart.chart_metres(station))," longest <=2 kn minutes old/new=",longest," minimum kn=",minimum)
	check(longest[0]>30 and longest[1]<longest[0],"seed 6 sustained calm regression at the fixed station")
	var physical:Vector2=air.chart.chart_metres(station)
	sky.set_observer(physical,Vector3(station.x,2.8,station.y))
	var sunset_time:=-1.
	for minute in 24*60:
		var elevation:float=air.sky(station,minute*60.).solar_elevation_deg
		if elevation<0 and elevation>-.6 and minute>30:
			sunset_time=minute*60.
			break
	check(sunset_time>=0,"dated sunset found")
	var elevation_at_sunset:=0.
	for delay in [0.,7200.]:
		game.clock=sunset_time+delay
		game.update_weather(0.)
		sky._update_frame(0.)
		var direction:Vector3=sky.celestial.sun
		var shader_dir:Vector3=sky.sky_material.get_shader_parameter("sun_dir")
		check(shader_dir.angle_to(direction)<.001 and sky.sun.global_basis.z.angle_to(direction)<.001,"solar direction agrees in sky and direct light")
		print("Sky offset ",delay," s, solar elevation ",sky.celestial.solar_elevation_deg," energy ",sky.sun.light_energy)
		if delay==0:elevation_at_sunset=sky.celestial.solar_elevation_deg
		else:check(sky.celestial.solar_elevation_deg<elevation_at_sunset-12. and sky.sun.light_energy<.01,"sky reaches night two hours after sunset")
	air.ear.cursor=game.clock
	air.probability=82
	game.write_save()
	var saved:Dictionary=air.snapshot()
	air.configure(400)
	check(game.read_save(),"actual career reload")
	check(air.snapshot().world==saved.world and air.ear.cursor==saved.ear.cursor,"season, wind seed, active time, rain history and listener restore")
	# Use normal sailing physics to carry a slow sloop through the same water.
	game.seed_weather=6
	air.configure(6)
	game.clock=0.
	game.p=station
	game.inspecting=true
	game.tied=false
	game.anchored=false
	game.ashore=false
	game.helm=true
	game.speed=.52
	game.sail=.2
	game.trim=.42
	game.heading=deg_to_rad(3.)
	var slow_minutes:=0
	var max_slow:=0
	for minute in 30:
		for step in 600:
			game._physics_process(.1)
		slow_minutes=slow_minutes+1 if game.wind_speed*1.943844<=2. else 0
		max_slow=maxi(max_slow,slow_minutes)
	print("Underway 30 min, displacement m=",game.p.distance_to(station)," final kn=",game.speed*1.943844," longest near-calm minutes=",max_slow)
	check(game.p.distance_to(station)>200. and max_slow<15,"slow sloop makes way under normal game physics")
	print("WEATHER_RESULT ",failures)
	game.queue_free()
	await process_frame
	quit(int(failures>0))
