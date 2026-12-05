extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.new_game(92)
	for k in 8:await process_frame
	var save=g.write_save()
	var start:Vector2=g.p
	if not save or not g.read_save() or start.distance_to(g.p)>1.:print("SAVE FAILED");quit(2);return
	print("LIVE ",g.p," merchants ",g.traffic.ships.size())
	var failures=0
	var walks=0
	var variants={}
	var a=g.atlas
	g.process_mode=Node.PROCESS_MODE_DISABLED
	var h
	for id in a.ports.size():
		h=load("res://harbor.gd").new()
		h.atlas=a;root.add_child(h)
		h.build(a.ports[id],id,g.ocean.foliage)
		h.position=Vector3(0,5000,0)
		await physics_frame
		for key in h.plan.waterfront:
			var room:Dictionary=h.plan.waterfront[key]
			var points:PackedVector2Array=[]
			var first:Vector2=room.front+h.waterfront.offset(room.spec.service_route[0])
			var apron:float=-float(h.plan.L)-6.4
			points.append(Vector2(-4.,0.));points.append(Vector2(apron,0.))
			points.append(Vector2(apron,first.y))
			for v in room.spec.service_route:points.append(room.front+h.waterfront.offset(v))
			var bad=false
			for i in range(1,points.size()):
				var n:=maxi(1,ceili(points[i-1].distance_to(points[i])/.23))
				for j in n+1:
					var xy:=points[i-1].lerp(points[i],float(j)/n)
					if not h.accessible(xy):
						if failures<18:print("WALKFAIL ",id," ",room.spec.id," leg ",i," ",xy," apron ",apron," collider ",not h.waterfront.clear(h,xy))
						bad=true;break
				if bad:break
			variants[room.spec.id]=1
			walks+=1
			if bad:failures+=1
		h.free()
	print("ROOMS ",walks," variants ",variants.size()," failed ",failures)
	quit(int(failures!=0 or walks!=a.ports.size()*4))
