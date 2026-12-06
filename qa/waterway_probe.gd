extends SceneTree
func _initialize():call_deferred("run")
func survey(lon:float,lat:float)->Vector2:
	return Vector2(152270.+2000.*lon,34530.-2000.*rad_to_deg(asinh(tan(deg_to_rad(lat)))) if lat>=10. else 14428.+(10.-lat)*2224.)
func run():
	var a=load("res://atlas.gd").new();a.setup()
	for site in [["Michigan",-87.,43.],["Huron",-82.5,44.8],["Superior",-87.5,47.5],["Erie",-81.,42.],["Ontario",-77.8,43.6],["Neva Bay",30.10,59.95],["Hormuz",56.3,26.58],["Cairo",31.23,30.04],["St Lawrence",-73.5,45.5]]:
		var at:=survey(site[1],site[2])
		print(site[0]," height ",a.height_at(at)," pilot ",a.world.tile(at))
	for id in a.ports.size():
		if a.ports[id].name!="Helsinki":continue
		var line:PackedVector2Array=a.world.from_ship(survey(30.1,59.95),id,a)
		var highest=-1000.;var total=0.
		for j in range(1,line.size()):
			var n:=ceili(line[j].distance_to(line[j-1])/3.)
			total+=line[j].distance_to(line[j-1])
			for k in n:highest=maxf(highest,a.height_at(line[j-1].lerp(line[j],float(k)/n)))
		print("NEVA ",line.size()," points, ",total," m, highest terrain ",highest)
	quit()
