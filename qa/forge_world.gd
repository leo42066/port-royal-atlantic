extends SceneTree
func _initialize():run.call_deferred()
var failures:=0
func check(ok:bool,msg:String):
	print("PASS " if ok else "FAIL ",msg)
	if not ok: failures+=1
func run():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g)
	g.set_process(false);g.set_physics_process(false);g.inspecting=true;g.new_game(18)
	var h=g.weather
	check(FileAccess.get_sha256(ForgeAtlanticClimate.PATH)=="1b567af4acf4f2d4250a6a684d1fa2513da67422b347e4bfa030749d1bc6e65c","release pack contains supplied monthly atlas")
	var worst:=0.
	for port in g.atlas.ports:
		var geo=ForgeVoyageMap.geographic(h.chart.chart_metres(port.p))
		worst=maxf(worst,geo.distance_to(Vector2(port.lat,port.lon)))
	check(h.chart.anchors.size()==49 and worst<.005,"49 port coordinates, maximum angular discrepancy "+str(worst))
	check(h.temperate_weight(g.atlas.ports[38].p)>.25 and h.temperate_weight(g.atlas.ports[18].p)<.25,"fair-weather HUD classification at Ushuaia and Colón")
	h.configure(9821)
	var v=h.world.wind_at(ForgeVoyageMap.metres(Vector2(5.6472,-77.5323)),1729579.59,10.)
	check(v.wind_ms.length()*1.94384>2.,"Pacific coastal cell seed 9821 wind kn "+str(v.wind_ms.length()*1.94384))
	var a=Vector2(15,65)
	var jan=ForgeAtlanticClimate.monthly(a,ForgeAstronomy.julian(1691,1,15,12)).marine_vector
	var jul=ForgeAtlanticClimate.monthly(a,ForgeAstronomy.julian(1691,7,15,12)).marine_vector
	check(jan.dot(jul)<0,"Arabian Sea seasonal wind reversal "+str(jan)+" / "+str(jul))
	h.configure(1691)
	worst=0.
	for lat in [-60,-30,0,30,60]:
		for t in [0.,180.*86400.]:
			var west=h.world.wind_at(ForgeVoyageMap.metres(Vector2(lat,-179.9999)),t,10.).wind_ms
			var east=h.world.wind_at(ForgeVoyageMap.metres(Vector2(lat,179.9999)),t,10.).wind_ms
			worst=maxf(worst,west.distance_to(east)*1.944)
	check(worst<.25,"date line paired wind discrepancy kn "+str(worst))
	g.preferences.show_section("Gameplay")
	for slider in [0,100]:
		g.preferences.probability_slider.value=slider
		h.configure(1691)
		var wet:=0
		for i in 336:
			h.advance(0.,1800.*i)
			if h.sample(g.atlas.ports[18].p).x>.01:wet+=1
		check(h.probability==slider and (wet==0 if slider==0 else wet>0),"Colón half-hourly wet readings at %d%% = %d/336"%[slider,wet])
	g.queue_free();await process_frame
	quit(int(failures>0))
