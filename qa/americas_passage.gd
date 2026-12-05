extends SceneTree
func _initialize():run.call_deferred()
var pressed=0
func steer(n:int):
	if pressed==n:return
	for k in [KEY_A,KEY_D]:
		var e=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=int(n)==(-1 if k==KEY_A else 1);Input.parse_input_event(e)
	Input.flush_buffered_events();pressed=n
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.set_process(false);g.set_physics_process(false);g.inspecting=true
	var c=g.panama
	var fails=0
	var scenario=int(OS.get_environment("WIND_SEED")) if OS.has_environment("WIND_SEED") else 1691
	for d in [1,-1]:
		g.new_game(18,0,0);g.seed_weather=scenario;g.weather.configure(scenario);g.tied=false;g.p=Vector2(c.CX,14982. if d>0 else 17133.)
		g.heading=PI if d>0 else 0.;g.set_dest(19 if d>0 else 18)
		g.update_weather(0.)
		var start:Vector2=g.p;var handoffs=0;var sailing=0.;var dist=0.;var tack=1
		var minwind=100.;var maxwind=0.;var stuck=0.;var took:=false
		for j in 19000:
			if handoffs==3 and not c.active():break
			if c.active():
				steer(0)
				if c.trips[-1].phase=="hold":
					g.deck=g.helm_position();g.toggle_walk();c.take()
				else:g._physics_process(1.)
				continue
			var gate:Vector2i=c.near(g.p)
			if gate.x>=0 and gate.y==d and c.at_entry()==gate:
				steer(0)
				if c.available(gate.x,d):
					if c.take():handoffs+=1
				else:g.anchored=true;g._physics_process(1.)
				continue
			var center:float=c.center(g.p.y+d*50)
			var aim:Vector2=Vector2(center-g.p.x,d*50.)
			var course:=atan2(aim.x,-aim.y)
			var relative:float=angle_difference(g.from,course)
			if absf(relative)<.87:
				if (g.p.x-center)*tack*d< -minf(42.,maxf(11.,c.width(g.p.y)*.35)):tack=-tack
				course=g.from+.90*tack
			var err:float=angle_difference(g.heading,course)
			steer(int(sign(err)) if absf(err)>.03 else 0)
			g.sail=1.;g.trim=clampf((absf(g.apparent)-.48)/2.58,0,1)
			var old:Vector2=g.p
			g._physics_process(.25)
			stuck=stuck+.25 if g.p.distance_to(old)<.008 else 0.
			if stuck>62.:break
			sailing+=.25;dist+=old.distance_to(g.p);minwind=minf(minwind,g.wind_speed*1.944);maxwind=maxf(maxwind,g.wind_speed*1.944)
		steer(0)
		print("PASSAGE ",d," handoffs ",handoffs," pos ",g.p," wind kn ",minwind,"-",maxwind," under sail ",sailing," seconds, sailed m ",dist," elapsed ",g.clock," stuck ",stuck)
		if handoffs!=3 or c.active():fails+=1
	print("PASSAGE FAILURES ",fails);quit(fails)
