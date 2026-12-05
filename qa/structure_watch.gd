extends SceneTree
func _initialize():call_deferred("watch")
func watch():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g)
	g.set_process(false);g.set_physics_process(false)
	var total:=0;var fail:=0;var ships:=0
	for i in g.atlas.ports.size():
		g.ocean.stream_at(g.atlas.ports[i].p)
		var h=g.ocean.harbors[i]
		var margin:=INF
		if h.plinths.size()!=h.plan.buildings.size():fail+=1
		for f in h.plinths:
			var b:AABB=f[1]
			if b.size.x<1. or b.size.z<1.:fail+=1
			for x in 11:
				for y in 11:
					var v:Vector3=f[0]*(b.position+b.size*Vector3(x*.1,0,y*.1))
					margin=minf(margin,h.ground(Vector2(v.x,v.z))-float(f[2]))
			total+=1
		if margin<0.:fail+=1
		var ship=h.get_node_or_null("BerthedMerchant")
		if ship:ships+=1
		if i==11 and not ship:fail+=1
		print("PORT ",g.atlas.ports[i].name," ",h.plinths.size()," min burial ",margin," merchant ",ship!=null)
		await process_frame
	print("AUDIT ",total," buildings ",ships," merchants ",fail," failures")
	quit(int(fail>0))
