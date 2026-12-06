extends SceneTree
# Controlled cameras and encounter start times; everything drawn by the playable game.
func _initialize():run.call_deferred()
func run():
	var dir=OS.get_environment("CAPTURE")
	var label=OS.get_environment("SHOT")
	var probe=OS.get_environment("PROBE")=="1"
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.set_process(false);g.set_physics_process(false);g.inspecting=true
	root.size=Vector2i(768,432)
	g.new_game(0,0,0);g.tied=false;g.ui.notice_time=0.;g.weather.configure(1691)
	g.traffic.reset_views();g.traffic.ships=[];g.traffic.initial=false;g.traffic.delay=1e7
	var t=g.traffic
	var wet=label in ["dive","breach","cask","flame"]
	g.p=t.station({"a":0,"b":15},t.track({"a":0,"b":15,"type":3}),.36) if wet else Vector2(-11.,-45.)
	var anchor:Vector2=g.p+Vector2(55,64)
	var start=0.;var span=5.
	var animal:Node3D
	var motion=load("res://environment/whale_motion.gd").new()
	var s:Dictionary
	var axis:=Vector2.ZERO
	var time_scale:=1.
	var lamp:Node3D
	var light_at:Vector3
	var offset=0.
	if label in ["dive","breach"]:
		animal=load("res://environment/humpback.tscn").instantiate()
		g.ocean.add_child(animal);motion.bind(animal,label=="breach")
		start=16.8 if label=="dive" else 17.
		span=12. if label=="dive" else 5.7
	elif label=="cask":
		g.econ.drift={"age":30.,"at":anchor,"item":"bait","amount":4}
	elif label=="flame":
		offset=19500.
	elif label in ["follow","evening"]:
		s={"a":0,"b":15,"type":3,"s":g.atlas.length_between(0,15)*.36,"pilot":2,"n":0}
		t.prepare(s,t.track(s));anchor=s.at
		axis=-Vector2.from_angle(s.bow);s.speed=2.1
		g.p=anchor+axis*70.;s.uid=0;s.away=0.;t.ships=[s];t.restore_local(t.snapshot(),g.p);span=6.
		if label=="evening":
			for now in range(0,40000,30):
				offset=now
				if g.weather.sky(anchor,now).sun.y<.085:break
	elif label in ["dock","dusk"]:
		s={"a":15,"b":0,"type":3,"s":0.,"pilot":2,"n":0}
		var lane=t.track(s)
		t.prepare(s,lane)
		anchor=t.position_on(s,lane,lane.length)
		axis=(t.position_on(s,lane,lane.length-4.)-anchor).normalized()
		s.distance=lane.length-(14. if label=="dock" else .01)
		s.at=t.position_on(s,lane,s.distance);s.bow=(-axis).angle()
		s.phase="warp_in";s.canvas=0.;s.speed=.8;s.uid=0;s.away=0.;t.ships=[s];t.restore_local(t.snapshot(),g.p)
		span=21. if label=="dock" else 4.
		if label=="dock":time_scale=3.
		if label=="dusk":
			for now in range(0,40000,30):
				offset=now
				if g.weather.sky(anchor,now).sun.y<.016:break
			print("DUSK ",offset," solar ",g.weather.sky(anchor,offset).sun.y)
	g.clock=offset;g.update_weather(.1);g._process(.1)
	g.vessel.hide()
	if label=="flame":
		g.vessel.show();lamp=g.ship_lamps
		g.econ.gear.lit=true
		if lamp.fires.size()==0:
			lamp=load("res://weather/lanterns.gd").new()
			g.vessel.add_child(lamp);lamp.candle_fixture(Vector3(.8,2.,-.8));lamp.use_working_light()
	g.ui.hud.hide()
	var fps:=12.
	var frames:=int(span*fps/time_scale)
	var sample_points={"dive":[2.,7.8,9.5,11.],"breach":[1.9,3.,3.4],"cask":[2.],"flame":[1.],"dock":[5.,20.],"dusk":[3.],"follow":[2.],"evening":[2.,4.,5.5]}
	var iters:int=sample_points[label].size() if probe else frames
	var last:=0.
	for j in range(-3,iters):
		var secs:float=0. if j<0 else (sample_points[label][j] if probe else j*time_scale/fps)
		var dt:=maxf(.001,secs-last);last=secs
		var now:float=start+secs
		g.clock=offset+secs*(330. if label=="evening" else 1.)
		g.update_weather(.03)
		g._process(minf(.26,dt));g.ui.hud.hide()
		var site:=Vector3(anchor.x,0.,anchor.y)
		var eye:Vector3;var look:Vector3
		g.eye.fov=34.
		if animal:
			var z:float=motion.travel(now)-motion.travel(start)
			animal.position=site-Vector3.BACK*z
			motion.update(animal,now,0.,g.ocean,g.clock,g.storm)
			look=site-Vector3.BACK*z+Vector3(0,0.8,1.2+2.*smoothstep(20.,26.,now))
			eye=site+Vector3(12.,2.05,2.4)
			if label=="breach":
				eye=site+Vector3(19.,2.5,4.);look=site+Vector3(0,2.8,-3.5);g.eye.fov=38.
			else:g.eye.fov=28.
			var blow=g.ocean.life.spout
			var age:=now-18.5
			blow.visible=label=="dive" and age>=0. and age<1.65
			if blow.visible:
				blow.global_position=animal.to_global(Vector3(0,1.28,-3.03))
				g.ocean.life.vapor.set_shader_parameter("age",age/1.65)
		elif label=="cask":
			g.sea_work.draw(g.clock)
			eye=site+Vector3(3.5-secs*.22,1.45,1.4);look=site+Vector3(0,.26,0)
		elif label=="flame":
			lamp.illumination(-1.,g.clock)
			var fire:Vector3=lamp.fires[0].global_position+g.chart_origin
			eye=fire+Vector3(.75,.05,.17)
			look=fire+Vector3.UP*.023
			g.eye.fov=33.
		else:
			if not t.visuals.has(0):t.update(.001,g.p,g.clock,g.ocean,0.)
			var point:Vector2=s.at
			var camp:Vector2=anchor+axis*26.+Vector2(-axis.y,axis.x)*32.
			if label=="follow":camp=point+axis*(35.+secs*.7)+Vector2(-axis.y,axis.x)*15.
			if label=="evening":camp=point+axis*24.-Vector2(-axis.y,axis.x)*27.
			if label=="dusk":camp=point+axis*8.+Vector2(-axis.y,axis.x)*24.
			eye=Vector3(camp.x,4.7,camp.y)
			look=Vector3(point.x,6.3,point.y)
			g.eye.fov=43.
		g.eye.global_position=eye-g.chart_origin;g.eye.look_at(look-g.chart_origin)
		if label=="dusk" and j==0:
			for name in ["DistantWick","BowWick"]:
				var light=t.visuals[0].get_node("SternLight/"+name)
				print(name," screen ",g.eye.unproject_position(light.global_position)," visible ",light.is_visible_in_tree()," brightness ",light.get_instance_shader_parameter("brightness"))
		g.ocean.observe(eye,true,false,true,.01)
		g.ocean.water.position=Vector3(roundf(eye.x/2.)*2.,0.,roundf(eye.z/2.)*2.)
		await process_frame
		await RenderingServer.frame_post_draw
		if j>=0:root.get_texture().get_image().save_jpg(dir+"/%04d.jpg"%j,.95)
	print("REEL ",label," frames ",iters," ",s.get("phase",""))
	quit()
