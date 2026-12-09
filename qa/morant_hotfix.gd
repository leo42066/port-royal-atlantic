extends SceneTree
const Fish=preload("res://career/fisheries.gd")
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,what:String):
	print("MORANT ", "PASS " if ok else "FAIL ", what)
	if not ok:failures+=1
func click():
	for down in [true,false]:
		var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=down
		Input.parse_input_event(event);Input.flush_buffered_events()
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	var morant:int=g.atlas.ports.find_custom(func(port):return port.name=="Port Morant")
	g.new_game(morant,0,2);g.ashore=false;g.helm=false;g.tied=false;g.deck=Vector2.ZERO;g.muted=true
	g.set_process(false);g.set_physics_process(false)
	g.econ.gear.pole=true;g.econ.gear.mallet=true;g.econ.gear.bait=291;g.pitch=-.16
	g._process(.02);g.frost.equip();g.angling.toggle();click()
	check(not g.frost.armed and g.econ.rod.get("phase")=="cast" and g.econ.gear.bait==290,"Port Morant deck, mallet to pole, one left click uses one of 291 bait")
	if g.econ.rod.get("phase")=="cast":
		g.angling.draw(g.clock);var first:Vector3=g.angling.tackle.cork.global_position
		g.angling.step(.16);g.angling.draw(g.clock+.16)
		check(g.angling.tackle.cork.visible and first.distance_to(g.angling.tackle.cork.global_position)>.1,"visible cast moves the float away from the pole")
	g.angling.put_away(false)
	for radius in [140,1600]:
		g.p=g.atlas.at(morant,Vector2(radius,0.));g.last_p=g.p;g.history_valid=false;g.pitch=-.16;g._process(.02)
		g.angling.toggle();click()
		var r:Dictionary=g.econ.rod
		check(r.get("phase")=="cast" and r.get("origin_zone")=="Tropical Atlantic" and g.angling.water(r.float_at) and g.econ.gear.bait==290,"ship casts into mapped water at "+str(radius)+" m off Port Morant")
		g.angling.put_away(false)
	g.angling.toggle();g.pitch=1.3;g._process(.02);click()
	check(g.econ.rod.is_empty() and g.econ.gear.bait==291 and g.ui.toast.text.contains("open water"),"invalid aim gives visible feedback and preserves bait")
	g.econ.rod={"phase":"landed","species":"Bar jack","grams":300,"cm":22.,"ashore":false,"origin_zone":"Tropical Atlantic"}
	g.econ.food=0;g.econ.water=0;g.econ.gear.bait=19*64
	click();check(g.econ.rod.get("phase")=="landed" and g.ui.toast.text.contains("Inventory full"),"full inventory explains retained catch and keeps it")
	g.econ.gear.bait=291;click()
	check(g.econ.rod.is_empty() and g.econ.gear.bait==291 and g.econ.pantry.bag.size()==1 and g.ui.toast.text.contains("Collected"),"next click collects retained catch only once without using bait")
	g.pitch=-.16;g._process(.02);click();check(g.econ.rod.get("phase")=="cast","can cast again after collecting")
	g.angling.put_away(false)
	g.open_desk("manifest");g.desk_cmd("book_page","fishing_guide")
	var rows:=Fish.guide_rows()
	var labels:PackedStringArray=[]
	for n in g.desk.list.find_children("*","Label",true,false):
		if n is Label:labels.append(n.text)
	check(rows.size()==43 and labels.has("Species landed · 1 / 43") and labels.has("Bar jack · Landed"),"journal guide shows all 43 species and this career's catches")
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
