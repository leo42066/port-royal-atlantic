extends SceneTree
func _initialize():call_deferred("test")
func test():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g);g.new_game(11,0,0);g.set_process(false);g.set_physics_process(false)
	var t=g.traffic
	var ship:Dictionary=t.catalog[17].duplicate(true);ship.s=.50*g.atlas.length_between(ship.a,ship.b)
	ship.uid=0;ship.away=0.
	t.ships=[ship];t.restore_local(t.snapshot(),g.p)
	var lane:Dictionary=t.track(ship)
	var prior:Vector2=t.station(ship,lane,.5)
	var dir:Vector2=(t.station(ship,lane,.505)-prior).normalized()
	var off:=0.;var angle:=0.;var maxspeed:=0.;var side:=0;var tacks:=0;var peak:=0.
	t.wind_cache[0]=[0.,-dir*7.]
	for j in 1600:
		t.update(.5,prior,0.,g.ocean,.1)
		var model:Node3D=t.visuals[0]
		var pos:=Vector2(model.position.x,model.position.z)
		var dx:=pos-prior
		var forward:=Vector2(-model.basis.z.x,-model.basis.z.z).normalized()
		if dx.length()>.1:
			var angle_diff:=absf(rad_to_deg(dx.angle_to(forward)))
			angle=maxf(angle,angle_diff)
		maxspeed=maxf(dx.length()*2.,maxspeed)
		off=maxf(off,absf(float(ship.offset)))
		if side!=0 and ship.side!=side:tacks+=1
		side=ship.side
		prior=pos
	peak=maxspeed
	t.wind_cache[0]=[0.,Vector2.ZERO]
	for j in 100:t.update(1.,prior,0.,g.ocean,0.)
	print("TRAFFIC tacks ",tacks," offset ",off," peak speed ",peak," heading mismatch ",angle," calm speed ",ship.speed)
	var fail:bool=angle>7. or tacks<2 or peak>3.9 or ship.speed>.01
	g.queue_free();await process_frame;quit(int(fail))
