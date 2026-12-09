extends SceneTree

var g
var ch
var output:=OS.get_environment("PRA_UI_REVIEW")
var failures:=0
var before:=false

func _initialize():call_deferred("run")

func check(ok:bool,note:String):
	print("MARITIME ","PASS " if ok else "FAIL ",note)
	if not ok:failures+=1

func settle():
	for i in 4:await process_frame

func draw():
	await settle()
	RenderingServer.force_draw(false)
	await settle()
	RenderingServer.force_draw(false)

func shot(file:String):
	await draw()
	var img:=root.get_texture().get_image()
	check(img.get_size()==Vector2i(1920,1080) and img.save_png(output.path_join(file+".png"))==OK,"screen "+file+" "+str(img.get_size()))

func inside(node:Control)->bool:
	var frame:=node.get_global_rect()
	return node.is_visible_in_tree() and Rect2(Vector2.ZERO,g.ui.root.size).grow(1.).encloses(frame)

func window_tests():
	root.disable_3d=true
	for size in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3440,1440),Vector2i(3840,2160)]:
		root.size=size
		await settle()
		check(root.size==size and inside(g.ui.map_panel) and ch.reading.get_visible_line_count()==1,"chart "+str(size))
		g.resume();g.hud()
		await settle()
		var lower:Rect2=g.ui.lower.get_global_rect()
		var belt:Rect2=g.inventory.hud_strip.get_global_rect()
		var health:Rect2=g.ui.vitals.get_global_rect()
		check(inside(g.ui.lower) and inside(g.inventory.hud_strip) and inside(g.ui.vitals) and not lower.intersects(belt) and not belt.intersects(health) and g.inventory.hud_strip.get_child_count()==9,"instruments, nine hotbar slots and survival gauges "+str(size))
		g.menu("pause")
		await settle()
		check(inside(g.ui.menu) and inside(g.ui.summary) and not g.ui.menu.get_global_rect().intersects(g.ui.summary.get_global_rect()),"pause "+str(size))
		g.menu_cmd("chart")
		await settle()

func rendered_depth():
	# Compare the cached shader output with CPU terrain at pixel centres, away
	# from the chart's thin antialiased coast edge. Soundings and grid overlay
	# a few pixels, so sample the local neighbourhood on the same depth band.
	var image:Image=ch.sheet.get_texture().get_image()
	var shallow:=0;var danger:=0;var wet:=0;var blue:=0
	for y in range(8,image.get_height()-8,3):
		for x in range(8,image.get_width()-8,3):
			var world:Vector2=ch.cached_focus+((Vector2(x+.5,y+.5)/ch.ink.scale)-ch.paper_size*.5)/ch.zoom
			var d:float=-g.atlas.height_at(world)
			var color:=image.get_pixel(x,y)
			if d>.14 and d<.53:
				shallow+=1
				if color.r>color.b+.16:danger+=1
			if d>3.:
				wet+=1
				if color.b>color.r:blue+=1
	check(shallow>5 and danger>shallow*.8 and wet>200 and blue>wet*.9,"terrain vs rendered water · amber %d/%d · deep %d/%d"%[danger,shallow,blue,wet])

func approach(id:int,load_text:String):
	var town:String=g.atlas.ports[id].name
	# Scan across the actual beach beyond either end of the quay, clear of
	# dock collision. Approach through 25 m in 0.25 m increments, then ground.
	var shore:=Vector2.INF
	var ahead:=Vector2.LEFT.rotated(g.atlas.ports[id].angle)
	for lateral in [100.,-100.,130.,-130.,160.,-160.,200.,-200.]:
		for step in range(320,-960,-1):
			var x:=step*.25
			var q:Vector2=g.atlas.at(id,Vector2(x,lateral))
			if -g.atlas.height_at(q)>.6 or -g.atlas.height_at(q-ahead*.25)<=.6:continue
			if -g.atlas.height_at(q-ahead*25.)<2.:continue
			shore=q;break
		if shore.is_finite():break
	check(shore.is_finite(),town+" shore transition found")
	if not shore.is_finite():return
	g.tied=false;g.helm=true;g.p=shore-ahead*25.;g.speed=2.;g.heading=Vector2.UP.angle_to(ahead)
	var clear:=true
	for i in range(99,0,-1):
		var to:=shore-ahead*i*.25
		g.advance_boat(to)
		clear=clear and g.p.distance_to(to)<.1 and ch.Survey.depth(g.atlas,to)>.6
	var last:Vector2=g.p
	var start:float=g.speed
	g.advance_boat(shore)
	var d:float=ch.Survey.depth(g.atlas,shore)
	check(clear and is_equal_approx(start,2.),town+" navigable approach · "+load_text+" · hull "+str(g.econ.hull))
	check(last.distance_to(g.p)<.1 and g.speed<start and d<=.6,town+" stopped at "+str(shore)+" · %.3f to %.3f m · "%[-g.atlas.height_at(last),d]+load_text)
	g.last_port=id;g.tied=true;g.speed=0.;g.snap_berth()

func navigation_test(id:int,hull:int):
	g.new_game(id,0,hull)
	g.set_process(false);g.set_physics_process(false)
	g._process(.02)
	g.ocean.stream_ports(g.p)
	check(g.ocean.harbors.has(id) and not g.ocean.harbors[id].dock_shapes.is_empty(),"dock collision shapes at "+g.atlas.ports[id].name)
	var matches:=true
	for outline in ch.Survey.fixed_docks(g.atlas.ports[id].city,id):
		var match_index:int=g.ocean.harbors[id].dock_shapes.find_custom(func(live):return live.points==outline.points)
		if match_index<0:matches=false
	check(matches,"remote pier outlines agree with live dock collision at "+g.atlas.ports[id].name)
	g.stow.sync();g.stow.step(.02)
	var empty:float=g.stow.draft_change
	approach(id,"light")
	var e=g.econ
	e.dice.seed=1695;e.offers_by_port.clear();e.make_board(id);e.accept(0)
	if e.lots.is_empty():
		check(false,"signed cargo");return
	var lot:Dictionary=e.lots[0]
	for j in mini(6,int(lot.qty)):
		var b:Dictionary=e.packages[str(lot.id)+"/"+str(j)]
		b.at=Vector3(j*.45-1.,0.,.5)
		e.move_piece(b,"hold")
	g.stow.sync();g.stow.step(.02)
	check(g.stow.draft_change>empty,"cargo sinkage %.5f to %.5f m"%[empty,g.stow.draft_change])
	approach(id,"loaded")

func commands():
	g.resume()
	for key in ["inventory","manifest","chart"]:
		g.menu("pause");g.menu_cmd(key)
		await settle()
		check(g.page==("desk" if key=="manifest" else key) and not g.ui.summary.visible,"pause shortcut "+key)
		g.resume()
	for key in ["statistics","reputation","fishing_guide","settings"]:
		g.menu("pause");g.menu_cmd(key)
		await settle()
		check(g.page==key and not g.ui.summary.visible,"journal "+key)
	g.preferences.show_section("Controls")
	await settle()
	var bindings:int=g.preferences.controls_box.get_child_count()
	g.preferences.search.text="hoist"
	g.preferences.search.text_changed.emit("hoist")
	await settle()
	var filtered:int=g.preferences.controls_box.get_child_count()
	g.preferences.search.text=""
	g.preferences.search.text_changed.emit("")
	await settle()
	check(filtered>0 and filtered<bindings and bindings>10 and g.preferences.controls_box.get_child_count()==bindings,"Controls filter and clear · %d / %d"%[filtered,bindings])
	g.resume();g.chart()
	await settle()
	for i in 3:
		ch.view_buttons[i].pressed.emit()
		check(ch.view_mode()==i,"chart level "+str(i)+" scale "+str(ch.zoom))
	ch.view(0)
	var anchor:Vector2=ch.size*.5+Vector2(81,-66)
	var mark:=InputEventMouseButton.new()
	mark.position=anchor;mark.button_index=MOUSE_BUTTON_LEFT;mark.shift_pressed=true;mark.pressed=true
	ch._gui_input(mark);mark.pressed=false;ch._gui_input(mark)
	check(ch.marks.size()==1 and ch.project_mark(ch.marks[0]).distance_to(anchor)<.2,"shift-click waypoint")
	if ch.marks.is_empty():return
	var target:Vector2=ch.marks[0]
	mark.button_index=MOUSE_BUTTON_WHEEL_UP;mark.shift_pressed=false;mark.pressed=true;ch._gui_input(mark)
	check(ch.project_mark(target).distance_to(anchor)<.2,"cursor-centred zoom")
	var zoom:float=ch.zoom
	var money:float=g.econ.money
	var dest:int=g.dest
	check(g.write_save("manual") and g.read_save() and ch.marks.size()==1 and ch.marks[0].distance_to(target)<.1 and absf(ch.zoom-zoom)<.001 and g.econ.money==money and g.dest==dest,"career, chart zoom, destination, silver and waypoint round trip")
	g.resume();g.chart();await settle()
	mark.position=ch.project_mark(target);mark.button_index=MOUSE_BUTTON_RIGHT;ch._gui_input(mark)
	check(ch.marks.is_empty(),"right-click removes mark")
	var start:=Time.get_ticks_usec()
	var total:=0.
	for i in 10000:total+=ch.Survey.depth(g.atlas,g.p+Vector2(i%100-50,i/100-50))
	check(is_finite(total),"10000 chart samples · %d us"%(Time.get_ticks_usec()-start))

func run():
	seed(1691)
	g=load("res://voyage.tscn").instantiate()
	root.add_child(g)
	ch=g.ui.chart
	before=str(ProjectSettings.get_setting("application/config/version")).contains("playtest.9.2-")
	var morant:int=g.atlas.ports.find_custom(func(port):return port.name=="Port Morant")
	g.new_game(morant,0,2)
	g.set_process(false);g.set_physics_process(false)
	g.muted=true;g.pitch=-.24;g.yaw=.12
	g._process(.02);g.ui.tick(30.);g.ui.toast.hide()
	await settle()
	if not output.is_empty():
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled=false
		g.hud()
		await shot("Deck-9.2" if before else "Deck-9.3")
		g.menu("pause");await shot("Before-9.2" if before else "After-9.3")
		g.resume();g.chart();await settle()
		if before:
			ch.focus_point=g.p;ch.zoom=2.5;ch.queue_redraw();await shot("Chart-9.2")
		else:
			ch.view(0);await shot("Chart-9.3");rendered_depth()
			var count:int=ch.survey.sheets
			for i in 16:ch.refresh_live();await process_frame
			await draw()
			check(ch.survey.sheets==count,"live updates reuse cached chart")
			ch.focus_point=g.atlas.ports[0].p;ch.queue_redraw()
			await shot("Royal-9.3");rendered_depth()
			ch.view(1);await shot("Regional-9.3")
			ch.view(2);await shot("World-9.3")
			ch.view(0);await window_tests()
			root.size=Vector2i(1920,1080)
			await draw()
			var ms:=Time.get_ticks_usec()
			for i in 12:
				ch.refresh_live();await process_frame;RenderingServer.force_draw(false)
			print("MARITIME Cached chart only · software OpenGL, 3D disabled, 12 frames · %.2f ms/frame"%((Time.get_ticks_usec()-ms)/12000.))
	else:
		check(not before,"9.3 pack")
		var docks:=0
		for id in g.atlas.ports.size():
			if ch.Survey.fixed_docks(g.atlas.ports[id].city,id).size()>=3:docks+=1
		check(docks==g.atlas.ports.size(),"permanent quay plans available for %d ports"%docks)
		await commands()
		g.resume()
		navigation_test(0,0)
		navigation_test(morant,2)
	g.free()
	await process_frame
	print("MARITIME failures=",failures)
	quit(int(failures>0))
