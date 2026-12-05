extends SceneTree
func _initialize():run.call_deferred()
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.set_process(false);g.set_physics_process(false);g.inspecting=true;g.new_game()
	var fails=0;var count=0
	for pair in g.traffic.AMERICAS:
		var ship={"a":pair[0],"b":pair[1],"type":0}
		var lane:Dictionary=g.traffic.track(ship);var steps:=ceili(lane.length/12.)
		var dry:=0
		for i in range(0,steps+1):
			var pos:Vector2=g.traffic.station(ship,lane,float(i)/steps)
			if g.atlas.height_at(pos)>-.6 or g.panama.blocked(pos):dry+=1
			count+=1
		if dry:print("SHOAL ",pair," ",dry," of ",steps);fails+=1
	print("LANES ",count," failures ",fails);quit(fails)
