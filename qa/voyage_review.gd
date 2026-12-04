extends SceneTree
# Exercise the playable navigation UI and the gear and model regressions from
# the long voyage. Use a disposable user-data directory when running this test.
var failed:=0

func check(ok:bool,what:String):
	print("PASS " if ok else "FAIL ",what)
	if not ok:failed+=1

func button(chart,point:Vector2,key:int,down:bool,shift:=false):
	var event:=InputEventMouseButton.new()
	event.button_index=key;event.position=point;event.pressed=down;event.shift_pressed=shift
	chart._gui_input(event)

func _initialize():call_deferred("run")

func run():
	var game=load("res://voyage.tscn").instantiate()
	root.add_child(game)
	game.new_game(5,game.ocean.surface_weather.FAIR,0)
	game.set_physics_process(false);game.set_process(false)
	game.set_dest(12)
	game.chart()
	var chart=game.ui.chart
	var click:=Vector2(340,220)
	button(chart,click,MOUSE_BUTTON_LEFT,true,true)
	button(chart,click,MOUSE_BUTTON_LEFT,false)
	check(chart.marks.size()==1 and game.route_points.size()==3,"Custom mark becomes a course leg")
	var drag:=InputEventMouseMotion.new()
	drag.button_mask=MOUSE_BUTTON_MASK_LEFT;drag.position=click+Vector2(41,-16)
	button(chart,click,MOUSE_BUTTON_LEFT,true)
	chart._gui_input(drag);button(chart,drag.position,MOUSE_BUTTON_LEFT,false)
	var moved:Vector2=chart.marks[0]
	var stamp:Vector2=chart.focus_point
	check(chart.project(moved).distance_to(drag.position)<.1,"Drag moves the actual route mark")
	var zoom:float=chart.zoom
	game.write_save()
	chart.marks.clear();chart.focus_point=Vector2.ZERO;chart.zoom=.001
	check(game.read_save() and chart.marks.size()==1 and chart.marks[0].distance_to(moved)<.01 and chart.focus_point==stamp and absf(chart.zoom-zoom)<.0001,"Save and resume restores plotted chart and view")
	button(chart,chart.project(moved),MOUSE_BUTTON_RIGHT,true)
	check(chart.marks.is_empty() and game.route_points.size()>3,"Deleting last mark restores atlas course")
	game.p=game.atlas.ports[12].p
	game.set_dest(12)
	check("0.00 nm remaining" in game.chart_info.text and "24.27 nm total" in game.chart_info.text,"Remaining and total at Jamestown")
	var distances=[]
	for speed in [9.,23.,0.]:
		game.ocean.wind_sea.advance(900.,Vector2.RIGHT*speed/1.94384)
		var low:=INF;var high:=-INF
		for i in 600:
			var level:float=game.ocean.wind_sea.displacement(Vector2(55,18),float(i)*.1)
			low=minf(low,level);high=maxf(high,level)
		distances.append(high-low)
	check(distances[1]>distances[0]*2. and distances[2]<distances[1],"Dry wind builds waves and swell decays in a lull")
	var count:=0
	for seed_value in range(1,33):
		var rng:=RandomNumberGenerator.new();rng.seed=seed_value
		var fish={"species":"Mahi-mahi","power":preload("res://fishing/catalog.gd").SPECIES["Mahi-mahi"][5],"random_state":rng.state}
		game.angling.sim.begin(fish)
		var pulling:=false
		for i in 9000:
			var away:bool=fish.pattern in ["warning","run"] and fish.get("run_out",false)
			if fish.tension>(57. if away else 71.):pulling=false
			if fish.tension<(34. if away else 42.):pulling=true
			var result:String=game.angling.sim.advance(fish,1./60.,pulling,.4)
			if result!="":
				if result=="land":count+=1
				break
	check(count>=24,"Deliberate pulls and releases land large fish in %d/32 seeded fights"%count)
	var shop=game.ocean.harbors[5]
	var french:=false;var role:=false
	for label in shop.signs:
		if label.text=="Bureau du Port":french=true
		if label.text=="SHIPPING OFFICE":role=true
	check(french and role,"Petite-Goâve office has both names mounted on the facade")
	game.queue_free();await process_frame;quit(1 if failed else 0)
