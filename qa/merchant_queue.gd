extends SceneTree
func _initialize():run.call_deferred()
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g);g.new_game(0,0,0);g.set_process(false);g.set_physics_process(false)
	var t=g.traffic
	t.schedule(.1,g.p,0.,g.ocean,.1)
	var fresh:bool=t.ships[0].phase=="berthed" and t.ships[1].phase=="sea" and t.ships[1].b==0
	for s in t.ships:t.refund(s)
	t.reset_views()
	var a={"a":1,"b":0,"type":0,"n":0,"s":g.atlas.length_between(1,0),"pilot":2}
	var b=a.duplicate()
	b.s-=140.
	t.ships=[a,b];t.restore_local({},g.p)
	var both:=false;var j:=-1;var k:=-1
	for sec in 1500:
		t.update(1.,g.p,sec,g.ocean,.1)
		if a.phase=="berthed" and a.a==0 and j==-1:j=sec
		if b.phase=="berthed" and b.a==0 and k==-1:k=sec
		if a.phase=="berthed" and b.phase=="berthed" and a.a==b.a:both=true
		if j>=0 and k>=0:break
	print("QUEUE fresh ",fresh," arrivals ",j," / ",k," double-booked ",both)
	g.queue_free();await process_frame;quit(int(not fresh or j<0 or k<=j or both))
