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
	var slow=100.
	var fast=0.
	for id in range(49,g.atlas.ports.size()):
		var town:Dictionary=g.atlas.ports[id]
		for t in [0.,21600.,86400.]:
			var wind:Vector2=g.weather.conditions(town.p,t).flow
			if not wind.is_finite():quit(3);return
			slow=minf(slow,wind.length());fast=maxf(fast,wind.length())
	var seam:Vector2=g.atlas.world.ORIGIN+Vector2(.1,228000.)
	var va:Vector2=g.weather.conditions(seam,0.).flow
	var vb:Vector2=g.weather.conditions(seam+Vector2(719999.8,0),0.).flow
	print("WEATHER ",(g.atlas.ports.size()-49)*3," points range m/s ",slow," to ",fast," seam difference ",va.distance_to(vb))
	if fast<=slow or va.distance_to(vb)>.2:quit(3);return
	var failures=0
	var walks=0
	var variants={}
	var a=g.atlas
	g.process_mode=Node.PROCESS_MODE_DISABLED
	var h
	var full=OS.get_environment("AUDIT_ALL")!="no"
	var ports=0
	var distinct_signs:Dictionary={}
	var placed_signs:=0
	for id in a.ports.size():
		if not full and not preload("res://world/yards.gd").HOME.has(a.ports[id].name):continue
		ports+=1
		h=load("res://harbor.gd").new()
		h.atlas=a;root.add_child(h)
		h.build(a.ports[id],id,g.ocean.foliage)
		h.position=Vector3(0,5000,0)
		await physics_frame
		var frontage:Dictionary={}
		for label in h.find_children("*","Label3D",true,false):
			var label_text:String=label.text.replace("\n"," ")
			frontage[label_text]=int(frontage.get(label_text,0))+1
		for key in h.plan.waterfront:
			var local_name:String=h.waterfront.business(a.ports[id].name,key).to_upper()
			if frontage.get(local_name,0)!=1 or distinct_signs.has(local_name):
				print("SIGN FAIL ",a.ports[id].name," ",key," ",local_name," count=",frontage.get(local_name,0))
				failures+=1
			else:
				distinct_signs[local_name]=true
				placed_signs+=1
			var room:Dictionary=h.plan.waterfront[key]
			var points:PackedVector2Array=[]
			var first:Vector2=room.front+h.waterfront.offset(room.spec.service_route[0])
			var apron:float=-float(h.plan.L)-6.4
			points.append(Vector2(-4.,0.));points.append(Vector2(apron,0.))
			points.append(Vector2(apron,first.y))
			for v in room.spec.service_route:points.append(room.front+h.waterfront.offset(v))
			if room.has("path"):points=room.path
			var bad=false
			for i in range(1,points.size()):
				var n:=maxi(1,ceili(points[i-1].distance_to(points[i])/.23))
				for j in n+1:
					var xy:=points[i-1].lerp(points[i],float(j)/n)
					if not h.accessible(xy):
						if failures<20:print("WALKFAIL ",id," ",room.spec.id," leg ",i," ",xy," apron ",apron," collider ",not h.waterfront.clear(h,xy))
						bad=true;break
				if bad:break
			variants[room.spec.id]=1
			walks+=1
			if bad:failures+=1
		h.free()
	g.free()
	await process_frame
	print("BUSINESS SIGNS placed=",placed_signs," distinct=",distinct_signs.size())
	print("ROOMS ",walks," variants ",variants.size()," failed ",failures)
	quit(int(failures!=0 or walks!=ports*4 or variants.size()!=48))
