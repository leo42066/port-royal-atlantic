extends SceneTree
func _initialize():run.call_deferred()
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.set_process(false);g.set_physics_process(false);g.inspecting=true;g.new_game()
	var tests=0;var slow=0;var longest=0;var where=""
	var jump=0.;var large=0;var angular=0.;var max_flow=0.
	var pairs:Array=g.traffic.AMERICAS+[[5,12],[18,19]]
	for pair in pairs:
		if pair==[17,21]:pair=[7,21] # Keep the original wind test stations.
		var path:PackedVector2Array=g.atlas.route(pair[0],pair[1])
		var total:float=g.atlas.length_between(pair[0],pair[1])
		for seed_i in [1691,17,9821]:
			g.weather.configure(seed_i)
			for days in [0.,2.,20.,180.]:
				for fraction in [.12,.35,.60,.82]:
					var left:float=fraction*total;var site:Vector2=path[-1];var delta=Vector2.RIGHT
					for j in range(1,path.size()):
						var seg:=path[j]-path[j-1]
						if left<seg.length():delta=seg.normalized();site=path[j-1]+delta*left;break
						left-=seg.length()
					var t:float=days*86400.+fraction*total/2.8
					var a:Vector2=g.weather.conditions(site,t).flow
					var b:Vector2=g.weather.conditions(site+delta*3.,t+1.).flow
					var diff=a.distance_to(b)*1.944
					jump=maxf(jump,diff);if diff>2.:large+=1
					if minf(a.length(),b.length())>2.:angular=maxf(angular,absf(rad_to_deg(a.angle_to(b))))
					max_flow=maxf(max_flow,a.length()*1.944)
					tests+=1
					if a.length()*1.944>=2.:continue
					slow+=1
					# Hold the ship fixed at the weak point. Sample each minute for up to three hours.
					for minute in range(1,181):
						var v:Vector2=g.weather.conditions(site,t+minute*60.).flow
						if v.length()*1.944>=2.:break
						if minute>longest:longest=minute;where="%s seed %d day %s"%[pair,seed_i,days]
	print("AIR %d observations. %d below 2 kn, longest remained below 2 kn for %d min (%s). Max vector delta %.3f kn, %d above 2 per sec, max turn over 4 kn %.2f degrees, peak %.2f kn"%[tests,slow,longest,where,jump,large,angular,max_flow])
	quit(1 if large or longest>30 or not slow else 0)
