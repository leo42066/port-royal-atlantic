extends SceneTree
func _initialize():run.call_deferred()
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.set_process(false);g.set_physics_process(false)
	g.inspecting=true;g.new_game(0)
	var c=g.panama;var used={};var opposite=false;var exclusive=true;var turns={}
	for second in 10800:
		c.step(1.)
		var lanes={}
		for v in c.trips.values():
			var k=Vector2i(v.f,v.d)
			if lanes.has(k):exclusive=false
			if lanes.has(Vector2i(v.f,-v.d)):opposite=true
			lanes[k]=true;used[k]=true
		for j in c.pilots.size():
			if c.pilots[j].at>=17550. or c.pilots[j].at<=14400.:turns[j]=true
	var ok=used.size()==6 and opposite and exclusive and turns.size()==3
	print("TRAFFIC ",used.size()," lanes, concurrent ",opposite," exclusive ",exclusive," arrivals ",turns.size())
	c.reset();g.tied=false;g.helm=true;g.p=Vector2(c.CX,c.STARTS[0]-60.);g.heading=PI
	ok=c.take() and ok
	g.wind_speed=0.
	for j in 150:c.step(1.)
	ok=ok and c.trips[-1].phase=="lift" and g.wind_speed==0.
	var first:float=c.trips[-1].elapsed
	for page in ["inventory","chest","chart",""]:
		g.page=page;g._physics_process(1.)
	ok=ok and is_equal_approx(c.trips[-1].elapsed,first+4.)
	g.page="pause";g._physics_process(1.)
	ok=ok and is_equal_approx(c.trips[-1].elapsed,first+4.)
	print("KEEPERS ",ok);quit(0 if ok else 1)
