extends SceneTree
const Map=preload("res://addons/atmosphere_forge/voyage/geography.gd")
const ChartProjection=preload("res://world/chart_projection.gd")
const FPS:=12
func _initialize():call_deferred("run")

func chart_point(host,metres:Vector2)->Vector2:
	var geo:=Map.geographic(metres)
	var current:=ChartProjection.point(geo.x,geo.y)
	# Inside the older Atlantic chart the local projection is fitted to the ports.
	for i in 12:
		var centre:Vector2=host.chart.chart_metres(current)
		var error:=Map.relative(metres,centre)
		if error.length()<.8:break
		var dx:=Map.relative(host.chart.chart_metres(current+Vector2(8.,0.)),centre)/8.
		var dy:=Map.relative(host.chart.chart_metres(current+Vector2(0.,8.)),centre)/8.
		var frame:=Transform2D(dx,dy,Vector2.ZERO)
		if absf(frame.determinant())<.001:break
		current+=frame.affine_inverse()*error
	return current

func natural_strike(world)->Dictionary:
	for slot in range(1,10):
		for x in range(-1,2):
			for z in range(-1,2):
				var cell:Dictionary=world.storms.descriptor(x,z,slot)
				if not cell.wet or not cell.electric or cell.intensity<.75:continue
				var point:Vector2=world.storms.at_time(cell,cell.birth+.54*ForgeVoyageStorms.LIFETIME).center
				for strike in world.storms.events(point,cell.birth+1200.,cell.birth+4400.):
					if strike.kind==0:return strike
	return {}

func run():
	var game=load("res://voyage.tscn").instantiate();root.add_child(game)
	game.inspecting=true;game.new_game(0,0,0);game.muted=false
	game.set_process(false);game.set_physics_process(false)
	game.tied=false;game.ashore=false;game.helm=true;game.history_valid=false;game.sail=.08
	var host=game.weather
	var world=host.world
	world.initialize(1691,ForgeAstronomy.julian(1691,7,17,0.),1.)
	var event:=natural_strike(world)
	if event.is_empty():quit(2);return
	var part:=0
	for offset:int in [11500,5000,750]:
		var point:=Map.travel(Vector2(event.end.x,event.end.z),Vector2(0.,offset))
		game.p=chart_point(host,point)
		var actual:Vector2=host.chart.chart_metres(game.p)
		if Map.relative(point,actual).length()>10.:
			push_error("Could not place deck by the recorded storm")
			quit(2);return
		var epoch:float=ForgeAstronomy.julian(1691,7,17,0.)
		var best:=INF
		var chosen:=epoch
		for minute in range(0,1440,3):
			world.epoch_jd=epoch+minute/1440.
			var sun:Vector3=world.sky_at(actual,event.time).sun
			var cost:=absf(sun.y+.014)
			if sun.x>0. and cost<best:best=cost;chosen=world.epoch_jd
		world.epoch_jd=chosen
		var look:=Map.relative(Vector2(event.source.x,event.source.z),actual)
		game.heading=atan2(look.x,-look.y)+.13
		game.pitch=.13;game.yaw=0.;game.clock=event.time-1.5
		game.ocean.reset_presentation()
		host.ear=host.ShipListener.new();host.ear.cursor=game.clock
		game.update_weather(.1);game.present_frame(.1,1.)
		var stamp:=0.
		var delay:=-1.
		var heard:=""
		var lightning=game.ocean.lightning
		var previously_seen:=0
		for frame in 130:
			stamp=(frame-18)/float(FPS)
			# A hard edit from the flash to immediately before the measured arrival.
			if frame>=42 and delay>2.5:stamp=delay-.45+(frame-42)/float(FPS)
			game.clock=event.time+stamp
			game.update_weather(1./FPS);game.present_frame(1./FPS,1.)
			if delay<0.:
				for queued in host.ear.pending:
					if queued.id==event.id:delay=queued.arrival-event.time
			if lightning.voices.size()>previously_seen:
				var voice:AudioStreamPlayer3D=lightning.voices.back()
				heard=voice.stream.resource_name
				print("ON-DECK AUDIO offset=",offset," frame=",frame," at_s=",stamp," take=",heard)
			previously_seen=lightning.voices.size()
			await process_frame
		var expected:String={11500:"far-",5000:"rolling-",750:"near-"}[offset]
		print("CLIP part=",part," offset=",offset," delay_s=",delay," take=",heard," location=",Map.geographic(actual)," chart=",game.p)
		if delay<0. or not heard.begins_with(expected):quit(3);return
		part+=1
	game.free();await process_frame;quit()
