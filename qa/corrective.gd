extends SceneTree
const Yard=preload("res://world/yards.gd")
const Response=preload("res://sail_response.gd")
var failed:=0
func check(ok:bool,label:String):
	if not ok:failed+=1;print("FAIL ",label)
func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g);await process_frame
	var title_line: String = g.ui.subtitle.text.get_slice("\n", 0)
	var displayed_build := title_line.get_slice("•", 1).strip_edges().replace(" Playtest ", "-playtest.").replace(" · Forge ", "-forge.")
	check(displayed_build == str(ProjectSettings.get_setting("application/config/version")), "start menu shows the packaged version")
	print("TITLE ", title_line)
	g.inspecting=true;g.muted=true
	g.new_game(0,-1,2);g.set_process(false);g.set_physics_process(false)
	var yards:=0
	for port in g.atlas.ports:
		check(Yard.sells(port.name)==(Yard.stock(port.name).size()>0),"port "+port.name)
		yards+=int(Yard.sells(port.name))
	check(yards==13,"builder count")
	print("CHART ",yards," purchasing yards / ",g.atlas.ports.size())
	for i in 14:
		var v=preload("res://fleet.gd").new();root.add_child(v);v.build(i%7,i<7)
		Yard.fit_ensign(v,Yard.CLASSIC[i%7])
		var flag=v.get_node("YardEnsign")
		for j in 12:
			var a:=TAU*j/12.
			Yard.fly(v,a,6.,5.)
			check(flag.basis.x.dot(Vector3(-sin(a),0.,cos(a)))>.999,"wrong tack")
		Yard.fly(v,0.,0.,10.)
		check(float(flag.material_override.get_shader_parameter("lift"))<.001,"calm")
		v.free()
	check(Yard.american().count("<polygon")==50 and Yard.american().count("<rect")==14,"canton and stripes")
	var lamp=preload("res://weather/lanterns.gd").new()
	root.add_child(lamp);lamp.candle_fixture(Vector3.ZERO)
	var pan=lamp.get_node("CandlePan")
	var wax=lamp.get_child(-1)
	check(abs((wax.transform*wax.get_aabb()).position.y-(pan.transform*pan.get_aabb()).end.y)<.001,"wax seating")
	check((pan.transform*pan.get_aabb()).end.y>-.109,"base joins body")
	lamp.free()
	g.p=Vector2(-4213,-31040);g.helm=false;g.tied=false;g.roll=true
	g.clock=83384.;g.weather.world.advance_to(g.clock)
	g._physics_process(1./60.)
	var mx:=0.
	for amount in [0.,.025,.065]:
		g.deck=Vector2(.31,2.23)
		var start:=Vector3(.31,g.deck_y(),2.23)
		g.last_deck=start;g.deck.x+=amount
		var end:=Vector3(g.deck.x,g.deck_y(),g.deck.y)
		for j in 21:
			var f:=j*.05
			g.yaw=f;g.present_frame(.005,f)
			var actual:Vector3=g.vessel.to_local(g.eye.global_position)
			mx=maxf(mx,actual.distance_to(start.lerp(end,f)+Vector3.UP*1.57))
	check(mx<.00008,"camera interpolation")
	print("CAMERA 63 samples worst local error ",mx*1000.," mm")
	check(g.interior.visible and g.eye.cull_mask&2!=0,"closed hold")
	g.passage.hatch_open=true;g.present_frame(.016,1.)
	check(g.interior.visible and g.passage.stairs.visible,"open hold")
	var af=g.ocean.atmosphere
	af._voyage_grid()
	for cycle in 3:
		var a:PackedByteArray=af.grid.duplicate()
		g.weather.world.advance_to(g.weather.world.seconds+9.)
		af.render_center.x+=1700.
		for j in 24:af._voyage_grid()
		check(af.grid==a,"cloud field snaps")
		var expected:PackedByteArray=g.weather.world.storms.cloud_texture(af.grid_anchor,24,8000.,af.grid_clock,g.weather.world.pressure,af.observer_metres,af.render_center)
		check(expected==af.target_grid,"sliced field differs")
		for j in 80:
			af.elapsed_real+=.1;af._voyage_grid()
			for k in a.size():check(abs(int(af.grid[k])-int(a[k]))<15,"cloud field step")
			a=af.grid
		check(af.grid==expected,"cloud target incomplete")
	for wind in [Vector2(215,8),Vector2(230,9)]:
		for course in [260,270,280,291,170]:
			var diff:=deg_to_rad(wind.x-course)
			var ms:float=wind.y/1.94384
			var speed:=0.
			for j in 900:
				var a:=absf(atan2(sin(diff)*ms,ms*cos(diff)+speed))
				var drive:=Response.drive(false,a,absf(diff))
				var eff:=maxf(.06,1.-1.55*absf(clampf((a-.48)/2.58,0,1)-.14))
				speed=lerpf(speed,Response.target(15.,ms,drive,1.,eff,0.),.02)
			check(is_finite(speed) and speed<=ms,"polar")
			print("POLAR ",wind," ",course," ",snappedf(speed*1.94384,.01))
	print("CORRECTIVE failed ",failed)
	quit(int(failed>0))
