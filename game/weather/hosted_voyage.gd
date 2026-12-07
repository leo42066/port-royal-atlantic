extends "res://weather/surface_weather.gd"

# Preserve the career's original Port Royal afternoon and civil date.
const EPOCH_JD := 2440587.5 + (-8804332800. + 50976. + 5.*3600.) / 86400.
const GRID_SIDE := 5
const GRID_STEP := 160.
var world := ForgeVoyageWeather.new()
var chart := preload("res://world/weather_map.gd").new()
const ShipListener=preload("res://weather/ship_storm_listener.gd")
var ear := ShipListener.new()
var probability := 25:
	set(value):
		probability = clampi(value, 0, 100)
		if ready_field:
			world.storms.set_probability(world.seconds, probability / 100.)
var ready_field := false
var observation := {}
var observation_point := Vector2(INF, INF)
var observation_time := -INF
var grid_base := Vector2(INF, INF)
var grid_time := -INF
var grid_texture: ImageTexture

func initialize(host):
	atlas = host
	chart.original=Rect2(host.origins,host.extent)
	chart.anchors = JSON.parse_string(FileAccess.get_file_as_string("res://voyage/data/chart.json")).ports
	for id in range(chart.anchors.size(),mini(49,host.ports.size())):
		var port=host.ports[id];chart.anchors.append([port.name,port.p.x,port.p.y,port.lat,port.lon,50.])
	roof_bounds = JSON.parse_string(FileAccess.get_file_as_string("res://data/roof_bounds.json"))
	configure(1691)
	select_port(0)

func configure(seed_value:int):
	world.initialize(seed_value, EPOCH_JD, probability / 100.)
	ear = ShipListener.new()
	ready_field = true
	observation_time = -INF
	grid_time = -INF

func reset(seed_value:int, _profile:int=-1):
	configure(seed_value)

func restore(saved:Dictionary, seed_value:int, clock:float, _old_rain:float):
	configure(seed_value)
	var same_checkpoint:bool = saved.has("world") and is_equal_approx(saved.world.get("seconds",-1.),clock)
	if same_checkpoint and world.restore(saved.world) and saved.get("ear",{}).has_all(["cursor","pending"]):
		ear.restore(saved.ear)
	else:
		world.advance_to(clock)
		ear.cursor = clock
	world.storms.set_probability(clock, probability/100.)

func snapshot()->Dictionary:
	return {"world": world.save_state(), "ear": ear.snapshot()}

func advance(_dt:float, clock:float):
	world.advance_to(clock)

func conditions(point:Vector2,t:float)->Dictionary:
	var air:=world.wind_at(chart.chart_metres(point),t,10.)
	var wind:Vector3=air.wind_ms
	return {"bearing":deg_to_rad(air.wind_from_deg),"speed_mps":wind.length(),"flow":Vector2(wind.x,wind.z)}

func sampled(point:Vector2)->Dictionary:
	if absf(world.seconds-observation_time)>.4 or point.distance_squared_to(observation_point)>400.:
		observation=world.sample(chart.chart_metres(point),world.seconds,2.)
		observation_point=point
		observation_time=world.seconds
	return observation

func liquid(s:Dictionary)->float:
	return sqrt(clampf(float(s.liquid_mm_h)/23.,0.,1.))

func sample(point:Vector2)->Vector2:
	var s:=sampled(point)
	return Vector2(liquid(s),s.wetness)

func cloud_cover()->float:
	return observation.get("cloud_cover",0.)

func rain_label(point:Vector2)->String:
	return str(sampled(point).precipitation_type).to_upper()

var pending_image:Image
var pending_base:=Vector2.INF
var pixel:=0
func update_ground(point:Vector2):
	var base := (point/GRID_STEP).floor()*GRID_STEP - Vector2.ONE*2.*GRID_STEP
	var instant:=not grid_texture or not is_finite(grid_time) or base.distance_to(grid_base)>GRID_STEP*2.
	if instant or (not pending_image and (base!=grid_base or absf(world.seconds-grid_time)>=5.)):
		pending_base=base;grid_time=world.seconds;pixel=0
		pending_image=Image.create_empty(GRID_SIDE,GRID_SIDE,false,Image.FORMAT_RGF)
	if pending_image:
		for j in (GRID_SIDE*GRID_SIDE if instant else 1):
			var x:=pixel%GRID_SIDE;var y:=pixel/GRID_SIDE
			var s:=world.sample(chart.chart_metres(pending_base+Vector2(x,y)*GRID_STEP),grid_time,2.)
			pending_image.set_pixel(x,y,Color(liquid(s),s.wetness,0.,1.))
			pixel+=1
			if pixel>=GRID_SIDE*GRID_SIDE:
				if grid_texture:grid_texture.update(pending_image)
				else:grid_texture=ImageTexture.create_from_image(pending_image)
				grid_base=pending_base;pending_image=null
				RenderingServer.global_shader_parameter_set("voyage_rain_grid",grid_texture)
				break
	RenderingServer.global_shader_parameter_set("voyage_surface_time",Vector4(grid_base.x,grid_base.y,fposmod(world.seconds,1024.),GRID_STEP))

func sky(point:Vector2,t:float)->Dictionary:
	return world.sky_at(chart.chart_metres(point),t)

func temperate_weight(point:Vector2)->float:
	return smoothstep(22.,39.,absf(ForgeVoyageMap.geographic(chart.chart_metres(point)).x))
