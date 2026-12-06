extends SceneTree
func _initialize():run.call_deferred()
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g);g.set_process(false);g.set_physics_process(false)
	var ports=[]
	var depths=FileAccess.open(OS.get_environment("SURVEY")+"/depth.bin",FileAccess.WRITE)
	var a=g.atlas
	for i in a.ports.size():
		var port=a.ports[i]
		ports.append({"name":port.name,"p":[port.p.x,port.p.y],"angle":port.angle,"piers":port.city.piers,"L":port.city.L})
		var harbor=load("res://harbor.gd").new()
		harbor.id=i;harbor.plan=port.city;harbor.atlas=a
		harbor.berth_merchant(load("res://art/quay_masonry.gd").new())
		var r:Rect2=harbor.moored_hull
		ports[-1]["static"]=[r.position.x,r.position.y,r.end.x,r.end.y]
		harbor.free()
		var heights=PackedFloat32Array()
		var lim=1560 if i==13 else 360
		for z in range(-lim,lim+1,3):
			for x in range(-lim,lim+1,3):heights.append(a.height_at(a.at(i,Vector2(x,z))))
		depths.store_buffer(heights.to_byte_array())
	var lanes={}
	for s in g.traffic.catalog:
		var points=[]
		var t=g.traffic.track(s)
		for v in t.points:points.append([v.x,v.y])
		lanes["%d-%d/%d"%[mini(s.a,s.b),maxi(s.a,s.b),s.type]]=points
	FileAccess.open(OS.get_environment("SURVEY")+"/survey.json",FileAccess.WRITE).store_string(JSON.stringify([ports,lanes]))
	quit()
