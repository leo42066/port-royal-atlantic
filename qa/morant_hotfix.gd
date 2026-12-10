extends SceneTree
const Fish=preload("res://career/fisheries.gd")
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,what:String):
	print("MORANT ", "PASS " if ok else "FAIL ", what)
	if not ok:failures+=1
func click(voyage=null):
	for down in [true,false]:
		var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=down
		Input.parse_input_event(event);Input.flush_buffered_events()
		if down and voyage:voyage.angling.step(2.)
func tap(code:Key):
	for down in [true,false]:
		var key:=InputEventKey.new();key.keycode=code;key.physical_keycode=code;key.pressed=down
		Input.parse_input_event(key);Input.flush_buffered_events()

func visible_button(parent:Control,caption:String)->Button:
	for button in parent.find_children("*","Button",true,false):
		if button.is_visible_in_tree() and button.text==caption:return button
	return null

func click_button(button:Button):
	var point:=button.get_global_rect().get_center()
	var move:=InputEventMouseMotion.new();move.position=point;move.global_position=point
	root.push_input(move,true)
	for down in [true,false]:
		var event:=InputEventMouseButton.new();event.position=point;event.global_position=point
		event.button_index=MOUSE_BUTTON_LEFT;event.pressed=down;root.push_input(event,true)

func capture(name:String):
	var out:=OS.get_environment("PRA_GUIDE_CAPTURES")
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(name+".png"))==OK,"captured "+name)

func test_menus(g):
	var journal=g.career_journal
	for ashore in [false,true]:
		g.ashore=ashore
		tap(KEY_J);await process_frame
		check(g.page=="desk" and g.journal_page=="manifest" and g.desk.title.text=="Cargo Manifest" and visible_button(g.desk.frame,"Fishing Guide")==null and visible_button(g.desk.frame,"Fishing guide")==null,"J opens cargo manifest aboard and ashore")
		if not ashore:await capture("Cargo-Manifest")
		tap(KEY_ESCAPE);tap(KEY_ESCAPE);await process_frame;await process_frame
		var entry:=visible_button(g.ui.menu,"Fishing Guide")
		check(g.page=="pause" and entry!=null,"Fishing Guide is directly on the pause menu")
		if entry==null:return
		if not ashore:
			await capture("Pause-Menu")
			click_button(entry)
		else:
			entry.grab_focus();tap(KEY_ENTER)
		await process_frame;await process_frame
		var labels:PackedStringArray=[]
		for label in journal.list.find_children("*","Label",true,false):labels.append(label.text)
		# The total stays above the scroll area while the species list moves.
		var total:=journal.plate.get_node_or_null("GuideCount") as Label
		var fixed_count:=is_instance_valid(total) and total.is_visible_in_tree() and total.text=="Species landed · 1 / 43"
		var shown:=0
		for row in Fish.guide_rows():
			if labels.has(row.name+" · Landed") or labels.has(row.name+" · Still to catch"):shown+=1
		check(g.page=="fishing_guide" and journal.page_box.visible and shown==43 and fixed_count and labels.has("Bar jack · Landed"),"pause guide shows all 43 fish and the saved catch count")
		var before:float=g.clock;g._physics_process(1.0)
		check(g.clock==before,"the guide keeps voyage time paused")
		if not ashore:await capture("Fishing-Guide")
		tap(KEY_ESCAPE);await process_frame
		check(g.page=="pause" and g.ui.menu.visible,"Escape returns from the guide to pause")
		tap(KEY_ESCAPE);await process_frame
		check(g.page=="","second Escape resumes the voyage")

func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	var morant:int=g.atlas.ports.find_custom(func(port):return port.name=="Port Morant")
	g.new_game(morant,0,2);g.ashore=false;g.helm=false;g.tied=false;g.deck=Vector2(1.5,1.);g.yaw=1.57;g.muted=true
	g.set_process(false);g.set_physics_process(false)
	g.econ.gear.pole=true;g.econ.gear.mallet=true;g.econ.gear.bait=291;g.pitch=-.16
	g.econ.gear.erase("angler");g.angling.saved_equipment()
	g._process(.02);g.frost.equip();g.angling.toggle();click(g)
	check(not g.frost.armed and g.econ.rod.get("phase")=="cast" and g.econ.gear.bait==290,"Port Morant deck, mallet to pole, one held left click uses one of 291 bait")
	if g.econ.rod.get("phase")=="cast":
		g.angling.draw(g.clock);var first:Vector3=g.angling.views[0].parts["float"].global_position
		g.angling.step(.16);g.angling.draw(g.clock+.16)
		check(g.angling.views[0].parts["float"].visible and first.distance_to(g.angling.views[0].parts["float"].global_position)>.1,"visible cast moves the float away from the pole")
	g.econ.rod.clear();g.angling.toggle()
	for radius in [140,1600]:
		g.p=g.atlas.at(morant,Vector2(radius,0.));g.last_p=g.p;g.history_valid=false;g.pitch=-.16;g._process(.02)
		var prior:int=g.econ.gear.bait
		g.angling.toggle();click(g)
		var r:Dictionary=g.econ.rod
		check(r.get("phase")=="cast" and r.get("origin_zone")=="Tropical Atlantic" and g.angling.water(r.float_at) and g.econ.gear.bait==prior-1,"ship casts into mapped water at "+str(radius)+" m off Port Morant")
		g.econ.rod.clear();g.angling.toggle()
	g.angling.toggle();g.pitch=1.3;g._process(.02);click()
	check(g.econ.rod.is_empty() and g.econ.gear.bait==288 and g.ui.toast.text.contains("open water"),"invalid aim gives visible feedback and preserves bait")
	g.econ.rod.merge({"phase":"landed","species":"Bar jack","grams":300,"cm":22.,"ashore":false,"origin_zone":"Tropical Atlantic"})
	g.econ.food=0;g.econ.water=0;g.econ.gear.bait=19*64
	click();check(g.econ.rod.get("phase")=="landed" and g.ui.toast.text.contains("Inventory full"),"full inventory explains retained catch and keeps it")
	g.econ.gear.bait=291;click()
	check(g.econ.rod.is_empty() and g.econ.gear.bait==291 and g.econ.pantry.bag.size()==1 and g.ui.toast.text.contains("Landed"),"next click collects retained catch only once without using bait")
	g.pitch=-.16;g._process(.02);click(g);check(g.econ.rod.get("phase")=="cast","can cast again after collecting")
	g.econ.rod.clear();g.angling.toggle()
	await test_menus(g)
	g.ashore=false
	var guide_path:=OS.get_environment("PRA_GUIDE_PATH")
	if not guide_path.is_empty():
		var file:=FileAccess.open(guide_path,FileAccess.WRITE);file.store_string(Fish.guide_markdown());file.close()
	g.resume();g.ui.prompt.text="Shipmaker's Canvas · To Port Royal · 1 crate · 85 lb · G release · Wheel reach · Q/R turn · Shift pitch · Ctrl roll"
	await process_frame;await process_frame
	var nav:Control=g.ui.prompt.get_parent().get_parent()
	check(not nav.get_global_rect().intersects(g.inventory.hud_strip.get_global_rect()) and not nav.get_global_rect().intersects(g.ui.vitals.get_global_rect()),"long cargo prompt clears hotbar and vitals")
	var shot:=OS.get_environment("PRA_HUD_CAPTURE")
	if not shot.is_empty() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw;root.get_texture().get_image().save_png(shot)
	var storm=g.ocean.lightning;var previous:=INF
	for distance in [400.,3500.,11000.]:
		storm.play_thunder(Vector3(0,0,-4),distance,123)
		var v:AudioStreamPlayer3D=storm.voices.back()
		var old_gain:=clampf(-1.-11.*log(1.+distance/520.)/log(10.)-7.*distance/14500.,-43.,-1.)
		check(is_equal_approx(v.volume_db,old_gain+6.) and v.volume_db<previous and v.stream!=null,"thunder recording and +6 dB distance mix at "+str(distance)+" m")
		previous=v.volume_db
	var sea:Vector2=g.weather.chart.chart_metres(g.p)
	var max_jump:=0.;var wind_jump:=0.
	for boundary in range(600,21601,600):
		var a:Dictionary=g.weather.world.sample(sea,float(boundary)-1.,3.,false)
		var b:Dictionary=g.weather.world.sample(sea,float(boundary)+1.,3.,false)
		max_jump=maxf(max_jump,absf(a.cloud_cover-b.cloud_cover));wind_jump=maxf(wind_jump,a.wind_ms.distance_to(b.wind_ms))
	print("WEATHER 36 ten-minute boundaries over six hours, maximum two-second change: cloud cover=",max_jump," wind m/s=",wind_jump)
	check(max_jump<.12 and wind_jump<2.,"no ten-minute weather step above thresholds on sampled Port Morant voyage")
	g.free();await process_frame;print("MORANT failures=",failures);quit(int(failures>0))
