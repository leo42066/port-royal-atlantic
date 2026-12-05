extends SceneTree
func _initialize():run.call_deferred()
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.set_process(false);g.set_physics_process(false);g.inspecting=true;g.new_game()
	g.weather.configure(1691)
	var fails=0
	for pair in [[0,18],[18,17],[39,40],[42,43],[44,46],[19,20],[20,27],[28,29],[30,37],[31,32],[34,35],[37,38],[5,12]]:
		var path:PackedVector2Array=g.atlas.route(pair[0],pair[1])
		var points=PackedVector2Array()
		for i in range(1,path.size()):
			var steps=maxi(1,ceili(path[i-1].distance_to(path[i])/350.))
			for j in steps:points.append(path[i-1].lerp(path[i],float(j)/steps))
		var v=PackedFloat32Array();var calms=0;var count=0;var streak=0;var max_streak=0;var held=0
		for seed_i in [1691,17,9821]:
			g.weather.configure(seed_i)
			for day in [0,180]:
				streak=0;var t=86400.*day
				for j in points.size():
					if j:t+=points[j-1].distance_to(points[j])/2.8
					var sample:Dictionary=g.weather.conditions(points[j],t)
					var kn:float=sample.speed_mps*1.94384
					if not is_finite(kn) or not is_finite(sample.bearing):fails+=1
					v.append(kn);count+=1
					if kn<2.:
						calms+=1;streak+=1
						for minute in range(1,181):
							if g.weather.conditions(points[j],t+minute*60.).speed_mps*1.94384>=2.:break
							held=maxi(held,minute)
							if minute==20:print("LIGHT AIR ",g.atlas.ports[pair[0]].name," seed ",seed_i," t ",t," location ",ForgeVoyageMap.geographic(g.weather.chart.chart_metres(points[j])))
					else:streak=0
					max_streak=maxi(max_streak,streak)
		v.sort()
		print("WIND %s to %s | %d samples | min %.2f median %.2f max %.2f | below 2 kn %d | consecutive %d | held min %d"%[g.atlas.ports[pair[0]].name,g.atlas.ports[pair[1]].name,count,v[0],v[v.size()/2],v[-1],calms,max_streak,held])
	g.weather.configure(1691);g.clock=120.;g.helm=true;g.tied=false;g.anchored=false
	for point in [Vector2(-7284,14730),Vector2(-7284,17310),Vector2(-7184,15810),Vector2(-7344,16610),Vector2(3500,12100),Vector2(-10300,44100),Vector2(72200,88000),Vector2(10000,165500)]:
		var sample:Dictionary=g.weather.conditions(point,g.clock)
		g.p=point;g.sail=1.;g.speed=0.;g.turn=0.;g.heading=sample.bearing+1.41;g.trim=.19;g.push_off_velocity=Vector2.ZERO;g.navigation_remainder=Vector2.ZERO
		if g.atlas.height_at(point)>-.6:print("INVALID WATER ",point);fails+=1;continue
		for k in 120:
			g._physics_process(.25)
		print("SAIL %s | wind %.1f kn from %.0f | speed %.1f kn | covered %.1f m"%[point,g.wind_speed*1.944,fposmod(rad_to_deg(g.from),360.),g.speed*1.944,g.p.distance_to(point)])
		if g.speed<.35 or g.p.distance_to(point)<10:fails+=1
	print("WIND FAILURES ",fails);quit(fails)
