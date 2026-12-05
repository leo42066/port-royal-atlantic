extends SceneTree
func _initialize():run.call_deferred()
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.set_process(false);g.set_physics_process(false);g.inspecting=true
	g.new_game(44,0,0)
	var path:PackedVector2Array=g.atlas.route(44,46)
	var left:float=(15553847.4641691-180*86400.)*2.8
	var course:=0.
	for i in range(1,path.size()):
		var delta:Vector2=path[i]-path[i-1]
		if left<=delta.length():
			g.p=path[i-1]+left*delta.normalized();course=atan2(delta.x,-delta.y);break
		left-=delta.length()
	g.seed_weather=9821;g.weather.configure(9821);g.clock=15553847.4641691
	g.update_weather(0.)
	var start:Vector2=g.p
	g.tied=false;g.anchored=false;g.heading=course;g.sail=1.;g.trim=.35;g.speed=0.
	print("START ",ForgeVoyageMap.geographic(g.weather.chart.chart_metres(start))," position ",start," course ",rad_to_deg(course)," true wind ",g.wind_speed*1.94384)
	var first:=-1;var weak:=0
	for j in 7200:
		g._physics_process(.25)
		if g.wind_speed*1.94384>=2. and first<0:first=j
		if g.wind_speed*1.94384<2.:weak+=1
	print("FINISH distance ",g.p.distance_to(start)," true wind ",g.wind_speed*1.94384," ship kn ",g.speed*1.94384," first over 2 kn seconds ",first*.25," time weak seconds ",weak*.25)
	quit(0 if first>0 and first<7200 and g.p.distance_to(start)>100. else 1)
