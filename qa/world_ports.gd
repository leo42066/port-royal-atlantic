extends SceneTree
func _initialize():call_deferred("test")
func test():
	var a=load("res://atlas.gd").new()
	a.setup()
	var bad=0
	var samples=0
	for pair in a.world.mesh.traffic:
		var line:PackedVector2Array=a.route(int(pair[0]),int(pair[1]))
		if line.size()<2:quit(2);return
		var hit:=false
		for j in range(1,line.size()):
			var n:=maxi(1,ceili(line[j-1].distance_to(line[j])/28.))
			for k in n+1:
				var p:Vector2=a.world.wrap(line[j-1].lerp(line[j],float(k)/n))
				samples+=1
				if a.height_at(p)>-.64 and not hit:
					hit=true
					print("SHOAL ",pair," ",p," depth ",a.height_at(p))
		if hit:bad+=1
	var lookup={}
	for id in a.ports.size():lookup[a.ports[id].name]=id
	for pair in [["Boston","London"],["Port Royal","Kochi"],["Port Said","Suez"],["Nagasaki","Honolulu"],["Honolulu","San Francisco"],["Suez","Zanzibar"],["Cádiz","Guangzhou"],["Salvador","Cape Town"]]:
		var start:Vector2=a.ports[lookup[pair[0]]].p
		var dest=int(lookup[pair[1]])
		var full:PackedVector2Array=a.world.from_ship(start,dest,a)
		if full.size()<2:bad+=1;continue
		var j=maxi(1,full.size()/2)
		var here:Vector2=a.world.wrap(full[j-1].lerp(full[j],.48))
		var part:PackedVector2Array=a.world.from_ship(here,dest,a)
		if part.size()<2 or part[0]!=here or a.world.wrap(part[-1]).distance_to(a.ports[dest].p)>.15:bad+=1
		for v in [full,part]:
			for k in range(1,v.size()):
				if not a.world.small_clear(v[k-1],v[k],a):bad+=1;print("SURVEY shoal ",pair)
	print("SURVEY 8 ocean and canal itineraries replanned at sea")
	print("SURVEY ports ",a.ports.size()," routes ",a.world.mesh.traffic.size()," samples ",samples," shoals ",bad)
	quit(int(bad>0))
