extends SceneTree
const Map=preload("res://addons/atmosphere_forge/voyage/geography.gd")
const Bank=preload("res://addons/atmosphere_forge/fx/thunder_bank.gd")
func _initialize():call_deferred("run")
func run():
	var game=load("res://voyage.tscn").instantiate();root.add_child(game)
	game.inspecting=true;game.new_game(0,0,0);game.set_physics_process(false);game.set_process(false)
	var host=game.weather
	var world=host.world
	world.initialize(1691,ForgeAstronomy.julian(1691,7,17,0.),1.)
	var event:Dictionary={}
	for slot in range(1,10):
		for x in range(-1,2):
			for z in range(-1,2):
				var c:Dictionary=world.storms.descriptor(x,z,slot)
				if not c.wet or not c.electric or c.intensity<.75:continue
				var p:Vector2=world.storms.at_time(c,c.birth+.54*ForgeVoyageStorms.LIFETIME).center
				for bolt in world.storms.events(p,c.birth+1200.,c.birth+4400.):
					if bolt.kind==0:event=bolt;break
				if not event.is_empty():break
			if not event.is_empty():break
		if not event.is_empty():break
	if event.is_empty():quit(2);return
	var failures:=0
	for offset:int in [750,5000,11500,17000]:
		var observer:=Map.travel(Vector2(event.end.x,event.end.z),Vector2(0.,offset))
		host.ear=host.ShipListener.new()
		host.ear.cursor=event.time-.10;world.seconds=event.time+.01
		host.ear.poll(world,observer,3.)
		var index:int=host.ear.pending.find_custom(func(q):return q.id==event.id)
		if index<0:failures+=1;continue
		var queued:Dictionary=host.ear.pending[index]
		var elapsed:float=queued.arrival-event.time
		var restored=host.ShipListener.new();restored.restore(host.ear.snapshot())
		world.seconds=queued.arrival-.02
		var early:Array=restored.poll(world,observer,3.).thunder
		world.seconds=queued.arrival+.02
		var due:Array=restored.poll(world,observer,3.).thunder
		var correct:bool=not early.any(func(e):return e.id==event.id) and due.any(func(e):return e.id==event.id)
		var player=game.ocean.lightning
		var count:int=player.voices.size()
		player.play_thunder(Vector3(0,0,-5),queued.distance_m,queued.seed)
		var take:String=player.voices.back().stream.resource_name if player.voices.size()>count else "inaudible"
		var expected:String={750:"near-",5000:"rolling-",11500:"far-",17000:"inaudible"}[offset]
		correct=correct and take.begins_with(expected) and elapsed>0. and absf(queued.distance_m/elapsed-(331.3+.606*world.sample(observer,event.time,3.,false).temperature_c))<.05
		print("SEA STRIKE ",event.id," offset_m=",offset," source_m=",snappedf(queued.distance_m,.1)," delay_s=",snappedf(elapsed,.01)," sample=",take," pass=",correct)
		if not correct:failures+=1
	var storm_audio=game.ocean.lightning
	var before:int=storm_audio.voices.size()
	storm_audio.play_thunder(Vector3(0.,0.,-4.),14499.,779)
	var just_inside:bool=storm_audio.voices.size()==before+1
	storm_audio.play_thunder(Vector3(0.,0.,-4.),14500.,779)
	var at_cutoff:bool=storm_audio.voices.size()==before+1
	print("CUTOFF 14499 audible=",just_inside," 14500 suppressed=",at_cutoff)
	if not (just_inside and at_cutoff):failures+=1
	game.free();await process_frame;quit(int(failures>0))
