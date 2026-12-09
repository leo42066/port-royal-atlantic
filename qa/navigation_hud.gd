extends SceneTree

var g
var panel:Control
var failures:=0
var width:float
var output:=OS.get_environment("PRA_HUD_REVIEW")

func _initialize():call_deferred("run")

func check(ok:bool,description:String):
	print("HUD ", "PASS " if ok else "FAIL ",description)
	if not ok:failures+=1

func settle():
	await process_frame
	await process_frame
	await process_frame

func capture(name:String):
	await RenderingServer.frame_post_draw
	var picture:=root.get_texture().get_image()
	check(picture.save_png(output.path_join(name+".png"))==OK,"captured "+name+" "+str(picture.get_size()))

func tap(code:Key):
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=down
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func verify_layout(description:String):
	await settle()
	var rect:=panel.get_global_rect()
	var bottom:float=g.ui.hud.size.y-58.
	var valid:=panel.is_visible_in_tree() and is_equal_approx(rect.size.x,width)
	valid=valid and absf(rect.position.x-22.)<1. and absf(rect.end.y-bottom)<1.
	valid=valid and not rect.intersects(g.inventory.hud_strip.get_global_rect())
	valid=valid and not rect.intersects(g.ui.vitals.get_global_rect())
	for label in panel.find_children("*","Label",true,false):
		if label.is_visible_in_tree():
			var bounds:Rect2=label.get_global_rect()
			valid=valid and rect.grow_individual(-18,-12,-18,-12).encloses(bounds)
			valid=valid and label.get_visible_line_count()>=label.get_line_count()
	check(valid,description+" · "+str(rect))

func verify_menus():
	for pair in [[KEY_J,"desk"],[KEY_M,"chart"],[KEY_ESCAPE,"pause"]]:
		tap(pair[0])
		await process_frame
		check(g.page==pair[1],"opened "+pair[1])
		tap(KEY_ESCAPE)
		g.hud()
		check(g.page=="","returned to deck from "+pair[1])
		await verify_layout("after "+pair[1])

func verify_freight():
	var e=g.econ
	# The board uses a separate RNG. Reuse an offer whose distance rounds in ConfigFile.
	e.dice.seed=1695
	e.offers_by_port.clear()
	e.make_board(g.last_port)
	e.accept(0)
	check(e.lots.size()==1,"single signed freight order")
	g.hud()
	await verify_layout("one contract")
	var first:Dictionary=e.lots[0]
	var index:int=e.board.find_custom(func(row):return row.dest!=first.dest)
	check(index>=0,"second posted destination available")
	if index<0:return
	e.accept(index)
	var second:Dictionary=e.lots[1]
	check(second.dest!=first.dest,"two active contracts for different ports")
	g.hud()
	await verify_layout("multiple contracts")
	# 9.1 recognizes a remaining-stop count on delivery but its board only issues single destinations.
	second.remaining_stops=2
	var piece:Dictionary=e.packages[str(second.id)+"/0"]
	e.move_piece(piece,"hand")
	g.hud()
	check(g.ui.prompt.text.contains(e.freight_label(piece)),"carried package shows destination and handling prompt")
	await verify_layout("wrapped freight prompt with remaining_stops=2")
	check(g.ui.prompt.get_line_count()>1,"long cargo text wraps within the panel")
	e.move_piece(piece,"staged")
	g.hud()
	await verify_menus()
	var original:Array=e.lots.duplicate(true)
	check(g.write_save("manual") and g.read_save(),"save and reload active freight")
	var restored:Array=e.lots.duplicate(true)
	check(restored.size()==2,"both signed contracts reloaded")
	if restored.size()!=2:return
	# Decimal text can round the last bit of the computed nautical-mile distance.
	for i in original.size():
		var delta:=absf(original[i].contract_nm-restored[i].contract_nm)
		check(delta<1e-10,"contract %d distance round-trip error %.15f NM"%[i+1,delta])
		original[i].erase("contract_nm")
		restored[i].erase("contract_nm")
	check(restored==original and e.lots[1].get("remaining_stops")==2,"all other freight fields and stop count match exactly")
	g.resume()
	g.hud()
	await verify_layout("reloaded career")
	var legacy:=OS.get_environment("PRA_HUD_LEGACY")
	if not legacy.is_empty():
		var before:=FileAccess.get_sha256(legacy)
		check(g.read_save(legacy) and e.lots.size()==1 and e.lots[0].aboard==1,"populated 8.2 career with legacy freight in hold")
		g.resume()
		g.hud()
		await verify_layout("legacy freight")
		await verify_menus()
		check(FileAccess.get_sha256(legacy)==before,"original legacy save preserved")

func verify_sailing(morant:int):
	tap(KEY_E)
	check(g.helm,"took the helm")
	g.hud()
	await verify_layout("at helm")
	g.tied=false
	g.p=g.atlas.at(morant,Vector2(1600.,0.))
	g.last_p=g.p
	g.history_valid=false
	g.speed=3.
	var start:Vector2=g.p
	for frame in 15:g._physics_process(1./60.)
	g.hud()
	check(g.speed>0. and g.p.distance_to(start)>.05,"sailing off Port Morant")
	await verify_layout("under way")
	g.ui.set_navigation(["359°","18.8 kn","358° / 128 kn","100%","100%"],false,188)
	await verify_layout("three-digit wind, sail, sheet and FPS")
	g.fps=false
	g.hud()
	await verify_layout("FPS hidden")
	tap(KEY_E)
	var previous:Vector2=g.deck
	g.apply_walk(Vector2.UP,.18)
	check(not g.helm and g.deck!=previous,"left helm and walked on deck")
	g.hud()
	await verify_layout("walking")

func verify_windows():
	for size in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3440,1440),Vector2i(3840,2160)]:
		root.size=size
		await settle()
		check(root.size==size,"window resized to "+str(size))
		await verify_layout("resolution "+str(size))

func run():
	seed(1691)
	g=load("res://voyage.tscn").instantiate()
	root.add_child(g)
	var morant:int=g.atlas.ports.find_custom(func(port):return port.name=="Port Morant")
	g.new_game(morant,0,2)
	g.set_process(false)
	g.set_physics_process(false)
	g.muted=true
	g.fps=true
	g.helm=false
	g.deck=g.helm_position()
	g.pitch=-.24
	g.yaw=.12
	g.sail=.33
	g.trim=.40
	g.econ.gear.pole=true
	g.econ.gear.bait=291
	g.econ.gear.hook=true
	g.econ.rod={"phase":"landed","species":"Bar jack","grams":300,"cm":22.,"ashore":false,"origin_zone":"Tropical Atlantic"}
	g.seed_weather=1691
	g.weather.configure(g.seed_weather)
	g.clock=2.*86400.+(3.*3600.+46.*60.+1.)-fposmod((g.weather.world.utc(0.)-2440587.5)*86400.+g.longitude_seconds(),86400.)
	g.update_weather(.02)
	g.econ.gear.lamps[0].lit=true
	g._process(.02)
	g.ui.tick(30.)
	g.hud()
	panel=g.ui.prompt.get_parent().get_parent()
	await settle()
	width=panel.size.x
	var rect:=panel.get_global_rect()
	print("HUD viewport=",root.size," canvas=",g.ui.hud.size," bounds=",rect," strip=",g.ui.navigation[0][0].get_parent().get_combined_minimum_size()," prompt=",g.ui.prompt.text," needs=",g.ui.needs.text)
	var original:=str(ProjectSettings.get_setting("application/config/version")).contains("playtest.9.1-")
	if not output.is_empty():
		await capture("Before-9.1" if original else "After-9.2")
	if original:
		check(absf(rect.end.x-(g.ui.hud.size.x*.78-14.))<1.1,"reproduced 9.1 right anchor at Port Morant")
	else:
		check(width<500. and width>350.,"compact panel")
		await verify_layout("alongside Port Morant with 291 bait and landed fish")
		if not output.is_empty():
			root.disable_3d=true
			await verify_windows()
		else:
			await verify_sailing(morant)
			await verify_freight()
	g.free()
	await process_frame
	print("HUD failures=",failures)
	quit(int(failures>0))
