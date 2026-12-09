extends Node3D
const Stores=preload("res://career/stores.gd")
const Weight = preload("res://ui/weight.gd")
const Fleet=preload("res://fleet.gd")
const Harbor=preload("res://harbor.gd")
const Economy=preload("res://freight_book.gd")
const SAVE="user://world-v1.cfg"
const AMERICAS_SAVE="user://americas-v1.cfg"
const ATLANTIC="user://atlantic-v3.cfg"
const PREVIOUS="user://atlantic-v2.cfg"
var inspecting=false
var atlas=preload("res://atlas.gd").new()
var ocean=preload("res://sea_world.gd").new()
var water_drift=preload("res://water_drift.gd").new()
var econ=Economy.new()
var dock_contact=preload("res://art/dock_collision.gd").new()
const SailResponse=preload("res://sail_response.gd")
var ice=preload("res://world/ice.gd").new()
var traffic=preload("res://traffic.gd").new()
var ui=preload("res://interface.gd").new()
var preferences=preload("res://ui/preferences.gd").new()
var title_theme=preload("res://music/title_theme.gd").new()
var voyage_music = preload("res://music/voyage_playlist.gd").new()
var menu_song := -1
var saved_song: Dictionary = {}
var career_journal=preload("res://career/journal.gd").new()
var journal_shade:=ColorRect.new()
var inventory_from_desk := false
var inventory = preload("res://personal_inventory.gd").new()
var desk=preload("res://freight_desk.gd").new()
var eye:=Camera3D.new()
var outfitter=preload("res://fishing/outfitter.gd").new()
var vessel
var passage = preload("res://deck_passage.gd").new()
var stow=preload("res://stowage.gd").new()
var angling=preload("res://fishing/angler.gd").new()
var supply_chest=preload("res://ships_chest.gd").new()
var galley=preload("res://galley/station.gd").new()
var sea_work=preload("res://deck_life.gd").new()
var p:=Vector2.ZERO
var foot:=Vector2.ZERO
var deck:=Vector2.ZERO
var below=false
var below_at:=Vector2.ZERO
var interior
var heading=0.
var yaw=0.
var pitch=-.12
var speed=0.
var turn=0.
var sail=.48
var trim=.42
var apparent=1.3
var from=1.55
var heel=0.
var storm=.025
var clock=0.
var deck_wetness:=0.
var mount_lamps=preload("res://weather/ship_lantern_mounts.gd").new()
var ship_lamps:Node3D
var wind_speed := 6.3
var gust_front := 0.0
var seed_weather=1691
var weather=preload("res://weather/hosted_voyage.gd").new()
var tied=true
var ashore=false
var helm=true
var anchored=false
var last_port=0
var dest=1
var active=false
var page="start"
var charts=false
var roll=true
var low=false
var muted=false
var fps=false
var update_t=0.
var profiles=preload("res://ui/career_saves.gd").new()
var next_auto_ms:=0
var played_seconds:=0.
var cursor=1
var route_points:=PackedVector2Array()
var discovery_note:Label
var chart_note:Label
var chart_info:Label
var chart_selector:OptionButton
var closest=0
var lookout=preload("res://lookout.gd").new()
var station=""
var collision_timer=0.
var push_off_velocity := Vector2.ZERO
var navigation_remainder := Vector2.ZERO
var dirty_loads=true
var town_last=-1
var traffic_t=0.
var journal_page=""
const SAVE_FIELDS=["below","below_at","p","foot","deck","heading","yaw","pitch","speed","turn","sail","trim","heel","storm","clock","seed_weather","tied","ashore","helm","anchored","last_port","dest","cursor"]
# Atlas, saves, and ship simulation use chart metres. Scene global transforms
# use a nearby origin so small fittings and camera offsets retain precision.
var offshore=preload("res://americas/offshore.gd").new()
var panama=preload("res://americas/panama.gd").new()
var landmarks=preload("res://world/landmarks.gd").new()
var inland=preload("res://world/inland_locks.gd").new()
var chart_origin:=Vector3.ZERO
var player_frame:=Node3D.new()
func shift_frame(at:Vector2):
	var pos:=Vector3(at.x,0.,at.y)
	if pos.distance_squared_to(chart_origin)<256.*256.:return
	var old:=chart_origin
	chart_origin=pos.snapped(Vector3(128.,1.,128.))
	position=-chart_origin
	atlas.scene_origin=chart_origin
	player_frame.position=chart_origin
	passage.position=chart_origin
	angling.position=chart_origin
	angling.tackle.shift_effects(old-chart_origin)
	RenderingServer.global_shader_parameter_set("chart_origin",chart_origin)

func measure_trip():
	var driver=preload("res://review/measure.gd").new()
	await driver.measure(self,180,"res://review/trip_fixture.json",OS.get_environment("PRA_PROFILE_OUTPUT"))

func _ready():
	if "--log-voyage" in OS.get_cmdline_user_args():add_child(preload("res://review/live_frames.gd").new())
	if "--measure-trip" in OS.get_cmdline_user_args():call_deferred("measure_trip")
	RenderingServer.global_shader_parameter_set("chart_origin",chart_origin)
	add_child(player_frame)
	add_child(offshore);add_child(panama);panama.setup(self);ocean.panama=panama
	add_child(inland);inland.setup(self);ocean.inland=inland
	add_child(landmarks);landmarks.setup(self)
	ocean.sound=preload("res://weather/sea_rain_mix.gd").new()
	ocean.surface_weather=weather
	atlas.setup();econ.initialize(atlas);ocean.atlas=atlas;add_child(ocean);ocean.ready_world();ocean.stream_at(Vector2.ZERO)
	add_child(ice);add_child(traffic);traffic.weather=weather;traffic.setup(atlas,econ)
	add_child(stow);stow.setup(self)
	add_child(sea_work);sea_work.setup(self)
	add_child(passage);passage.setup(self)
	ocean.water.layers=4
	build_ship()
	player_frame.add_child(eye);eye.current=true;eye.near=.065;eye.far=15500;eye.fov=73
	for port in atlas.ports:ui.port_names.append(port.name)
	add_child(ui);ui.setup();ui.command.connect(menu_cmd)
	add_child(angling);angling.setup(self);outfitter.setup(self)
	add_child(galley);galley.setup(self)
	supply_chest.setup(self)
	add_child(desk);desk.setup(ui);desk.action.connect(desk_cmd)
	ui.root.add_child(journal_shade)
	journal_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.C.backdrop(journal_shade,"harbor",Color("#dadbe7"));journal_shade.color=Color.BLACK;journal_shade.mouse_filter=Control.MOUSE_FILTER_STOP;journal_shade.hide()
	inventory.setup(ui)
	inventory.closed.connect(close_inventory)
	inventory.hook_requested.connect(func():
		close_inventory()
		if sea_work.hook.ready_to_use():
			sea_work.hook.equipped=true;sea_work.hook.show()
		else:ui.message("Walk on deck with empty hands to equip the rope hook."))
	inventory.carry_supply.connect(func(id):
		if stow.unpack_supply(id):
			resume()
			write_save()
		else:inventory.refresh(econ,"Free your hands and leave the helm before handling supplies."))
	inventory.mount_lantern.connect(func(index):
		if mount_lamps.begin(index):
			resume()
			ui.message("Aim at ship timber · Left click to hang · Right click to cancel.")
		else:inventory.refresh(econ,"Walk freely aboard with empty hands and your pole stowed.")
	)
	inventory.fishing_requested.connect(func():
		var why: String = angling.blocker()
		if why != "" and not angling.equipped:
			inventory.refresh(econ, why)
			return
		resume()
		angling.toggle()
	)
	inventory.fish_action.connect(func(species,action_name):
		var text: String=econ.food_action(species,action_name,not ashore)
		inventory.refresh(econ,text)
		write_save()
	)
	inventory.provision_requested.connect(use_provision)
	setup_chart()
	add_child(voyage_music)
	preferences.setup(self)
	voyage_music.bus = preferences.MUSIC_BUS
	add_child(title_theme)
	title_theme.setup(ui, preferences.MUSIC_BUS)
	ui.root.add_child(career_journal);career_journal.setup(self)
	econ.contract_resolved.connect(on_contract_result)
	menu("start")
	if DisplayServer.get_name()=="headless" and not OS.get_environment("PRA_AUTOSAVE_AUDIT").is_empty():
		preload("res://review/autosave_audit.gd").run.call_deferred(self)

	# Export templates run the same fixed QA scripts through their normal startup scene.
	var suite:=OS.get_environment("PRA_HOTFIX_QA")
	if DisplayServer.get_name()=="headless" and not suite.is_empty() and not get_tree().has_meta("inventory_qa"):
		if suite in ["fishing2","inventory_hotfix","inventory_migration","angling","fish_market_awards","career_systems","loose_gear","voyage_two","ship_lanterns","morant_hotfix","ground_tackle_inspection","sea_strike_audio","extended_watch","career_expansion","navigation_hud","maritime_review"]:
			get_tree().set_meta("inventory_qa",true)
			var tree:=get_tree()
			var runner:Script=load("res://review/hotfix_tests/"+suite+".gd")
			if runner==null:
				tree.quit(2)
				return
			tree.set_script(runner)
			queue_free()
			tree.call_deferred("_initialize")

func build_ship():
	dock_contact.select_hull(econ.hull)
	if is_instance_valid(vessel):remove_child(vessel);vessel.queue_free()
	history_valid=false
	vessel=Fleet.new();add_child(vessel);vessel.top_level=true;vessel.build(econ.hull)
	var yards=preload("res://world/yards.gd")
	yards.fit_ensign(vessel,yards.CLASSIC[econ.hull] if econ.builder=="" or econ.hull==6 else econ.builder)
	ship_lamps=preload("res://weather/ship_finish.gd").rig(vessel)
	if vessel.ocean_rig:
		interior=preload("res://art/atlantic_fleet/ocean_hold.gd").new()
		interior.configure(vessel.ocean_rig)
	elif vessel.merchant:
		interior=preload("res://art/merchant/merchant_hold.gd").new()
	elif vessel.ketch:
		interior=preload("res://art/ketch/ketch_hold.gd").new()
	else:
		interior=preload("res://hold.gd").new()
	vessel.add_child(interior)
	interior.position.y=-.18 if vessel.ocean_rig else -.47 if vessel.ketch else (-.12 if vessel.merchant else (-1.145 if econ.hull==0 else -2.))
	interior.build(Fleet.BEAM[econ.hull],Fleet.LENGTH[econ.hull],econ.hull==0)
	if vessel.sloop:
		var marking:=Label3D.new()
		marking.name="ToolLockerMark"
		marking.text="SHIP’S TOOLS"
		marking.font=preload("res://assets/title.ttf")
		marking.font_size=32
		marking.pixel_size=.00265
		marking.outline_size=0
		marking.modulate=Color("#d5bf93")
		marking.shaded=true
		marking.layers=2
		marking.position=Vector3(0,.382,-2.554)
		interior.add_child(marking)
	interior.hide()
	ocean.water_mat.set_shader_parameter("open_shallop",econ.hull==1)
	deck=helm_position();dirty_loads=true
	stow.reset_ship()
	frost=preload("res://career/ship_icing.gd").new()
	frost.setup(self)
	var widths:=PackedFloat32Array()
	for i in 25:
		var z:float=(i/24.-.5)*stow.length
		widths.append(maxf(0.,stow.half_width(z)-.10) if i>0 and i<24 else 0.)
	ocean.water_mat.set_shader_parameter("hull_widths",widths)
	ocean.water_mat.set_shader_parameter("hull_length",stow.length)
	passage.fit()
	lookout.fit(self)
	if econ.check_old_layout or econ.transit_count()>0:
		stow.land_old_freight(tied or ashore or p.distance_to(atlas.ports[last_port].p)<18.)
	econ.pantry.select_hull(econ.hull)
	if galley.game:galley.fit_ship()
	stow.sync()
	mount_lamps.fit(self)
func helm_position()->Vector2:
	if vessel.ocean_rig:return vessel.ocean_rig.deck_point(Vector2(-.71,8.16),false)
	return Vector2(-.71 if vessel.merchant else 0.,stern())
func stern()->float:return float(Fleet.LENGTH[econ.hull])*.34
func deck_y()->float:
	if vessel.cargo_rig:return vessel.cargo_rig.deck_y(deck.y,deck.x)
	if vessel.shallop:return vessel.shallop.footing(deck)
	if econ.hull==0:
		return 1.075+.21*pow(maxf(-deck.y/5.18,0.),2.6)+.145*pow(maxf(deck.y/5.12,0.),2.5)-.023*deck.x*deck.x
	var cabin=0.
	if econ.hull>=3 and deck.y>float(Fleet.LENGTH[econ.hull])*.20:cabin=1.44
	if econ.hull==5 and deck.y>float(Fleet.LENGTH[econ.hull])*.28:cabin=2.82
	return vessel.deck_height()+cabin
func setup_chart():
	var ch=ui.chart;var rect=ui.map_panel;rect.remove_child(ch)
	var margin:=MarginContainer.new();rect.add_child(margin)
	for edge in ["top","bottom","left","right"]:margin.add_theme_constant_override("margin_"+edge,12)
	var col:=VBoxContainer.new();margin.add_child(col);col.add_theme_constant_override("separation",7)
	ui.C.header(col,self,"chart")
	var body:=HBoxContainer.new();col.add_child(body);body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var left=ui.C.card(body,223,"panel",12,12)
	var top:=HBoxContainer.new();left.add_child(top)
	ui.Bridge.icon(top,"heading",33);ui.label(top,"Navigation Chart",20,ui.GOLD)
	ui.C.rule(left)
	ch.game=self
	for pair in [["Local","pin"],["Regional","chart"],["World","wheel"]]:
		var button:=Button.new();button.text=pair[0];button.toggle_mode=true
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT;button.custom_minimum_size.y=42
		ui.Style.mark(button,pair[1]);button.add_theme_font_size_override("font_size",18)
		button.pressed.connect(ch.view.bind(ch.view_buttons.size()))
		left.add_child(button);ch.view_buttons.append(button)
	ui.C.rule(left);ui.label(left,"Active Route",20,ui.GOLD)
	chart_selector=OptionButton.new();chart_selector.fit_to_longest_item=false;chart_selector.custom_minimum_size.x=170
	chart_selector.clip_text=true;left.add_child(chart_selector)
	for port in atlas.ports:chart_selector.add_item(port.name)
	chart_selector.item_selected.connect(set_dest)
	chart_info=ui.label(left,"Pilot’s chart",16);chart_info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	chart_info.size_flags_vertical=Control.SIZE_EXPAND_FILL
	ui.C.rule(left);ui.label(left,"Your Ship",20,ui.GOLD)
	ch.vessel_info=ui.label(left,"",15);ch.vessel_info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(ch);ch.size_flags_horizontal=Control.SIZE_EXPAND_FILL;ch.custom_minimum_size=Vector2(550,300)
	ch.atlas=atlas;ch.selected.connect(set_dest);ch.edited.connect(func():set_dest(dest))
	var right=ui.C.card(body,192,"panel",12,12)
	ui.label(right,"Chart Legend",20,ui.GOLD);ui.C.rule(right)
	for pair in [["pin","Port of call"],["anchor","Shipyard"],["heading","Your vessel"],["flag","Waypoint"]]:
		var symbol:=HBoxContainer.new();right.add_child(symbol);symbol.add_theme_constant_override("separation",10)
		ui.Bridge.icon(symbol,pair[0],20);ui.label(symbol,pair[1],15)
	ui.C.rule(right)
	ch.key_row(right,"route","Active route")
	ch.harbor_key_rows=VBoxContainer.new();right.add_child(ch.harbor_key_rows)
	for row in [["contour","Depth contour"],["shoal","Shoal < 2 m"],["danger","Grounding ≤ 0.60 m"],["dock","Dock"],["rock","Coastal rock"]]:
		ch.key_row(ch.harbor_key_rows,row[0],row[1])
	ch.legend=ui.label(right,"",14);ch.legend.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;ch.legend.add_theme_constant_override("line_spacing",6)
	var base=ui.C.card(col,0,"rail",13,6)
	var bar:=HBoxContainer.new();base.add_child(bar)
	ch.reading=ui.label(bar,"",15,ui.GOLD);ch.reading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for n in [1./1.45,1.45]:
		var b:=Button.new();b.text="+" if n>1. else "−";b.custom_minimum_size.x=44;b.tooltip_text="Zoom in" if n>1. else "Zoom out";b.pressed.connect(ch.zoom_by.bind(n));bar.add_child(b)
	var center:=Button.new();center.text="Center ship";ui.Style.mark(center,"wheel");bar.add_child(center);center.pressed.connect(ch.recenter)
	var close:=Button.new();close.text="Close  [M]";bar.add_child(close);close.pressed.connect(resume)
	var logline:=HBoxContainer.new();base.add_child(logline)
	discovery_note=ui.label(logline,"",13,ui.SOFT);discovery_note.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	chart_note=ui.label(logline,"",13,ui.GOLD);chart_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;chart_note.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	ui.label(base,"Click port   ·   Shift-click to add a waypoint   ·   Drag to move   ·   Right-click to erase   ·   Drag chart to pan   ·   Scroll to zoom",14,ui.SOFT)
var pilot=preload("res://pilot.gd").new()
var pilot_origin:=Vector2.INF
var remaining_nm:=0.
var pilot_bearing:=0.
func plan_from_ship():
	var global_voyage:bool=dest>=49 or atlas.nearest(p)>=49 or not Rect2(atlas.origins,atlas.extent).has_point(p)
	if not global_voyage:pilot.select(dest,atlas.origins, p.y>14000 or p.x>19700 or atlas.nearest(p)>=17 or last_port>=17)
	pilot_origin=p
	if ui.chart.marks.is_empty():
		route_points=atlas.world.from_ship(p,dest,atlas) if global_voyage else pilot.route(p,atlas.ports[dest].p,atlas)
	else:
		route_points=PackedVector2Array([p])
		for mark in ui.chart.marks:route_points.append(atlas.world.near_to(mark,route_points[-1]))
		route_points.append(atlas.world.near_to(atlas.ports[dest].p,route_points[-1]))
	cursor=1

func set_dest(id:int):
	var ch=ui.chart
	if id!=dest:ch.marks.clear()
	dest=id
	plan_from_ship()
	survey_log(id)
	ch.destination=id;ch.home=last_port;chart_selector.select(id)
	refresh_distance()
	ch.queue_redraw()
	var logtext="No dated merchant report."
	if econ.seen.has(id):
		var report=econ.seen[id];var lines=[]
		for bid in report.bids.slice(0,3):lines.append("%s %d silver (%d wanted)"%[str(bid[0]).capitalize(),bid[1],bid[2]])
		logtext="Last visit, %.0f min ago   •   "%(maxf(0.,clock-float(report.t))/60.)+(", ".join(lines) if lines.size() else "Warehouses supplied")
	chart_info.tooltip_text=logtext
	if chart_note:chart_note.text=logtext
func advance_marks():
	if absf(p.x-pilot_origin.x)>360000.:plan_from_ship()
	if not ui.chart.marks.is_empty():
		if p.distance_to(atlas.world.near_to(ui.chart.marks[0],p))<16.:
			ui.chart.marks.remove_at(0);plan_from_ship()
		return
	if route_points.size()<2:
		if p.distance_to(pilot_origin)>12.:plan_from_ship()
		return
	var turn_at:=route_points[1]
	var displacement:=p.distance_to(pilot_origin)
	if (route_points.size()>2 and displacement>4. and p.distance_to(turn_at)<23.) or displacement>180. or (displacement>22. and Geometry2D.get_closest_point_to_segment(p,pilot_origin,turn_at).distance_to(p)>20.):
		plan_from_ship()

func refresh_distance():
	advance_marks()
	var ch=ui.chart
	ch.vessel=p;ch.heading=heading
	if not route_points.is_empty():route_points[0]=p
	ch.track=route_points
	if page=="chart":ch.refresh_live()
	if route_points.size()<2:
		remaining_nm=-1.
		chart_info.text="No surveyed route · move into open water"
		return
	var delta:=route_points[1]-p
	pilot_bearing=fposmod(rad_to_deg(atan2(delta.x,-delta.y)),360.)
	remaining_nm=0.
	for i in range(1,route_points.size()):remaining_nm+=route_points[i-1].distance_to(route_points[i])/1852.
	chart_info.text="Ship → %s  ·  %03d°  ·  %.2f NM remaining"%[atlas.ports[dest].name,roundi(pilot_bearing)%360,remaining_nm]
	chart_info.tooltip_text=chart_info.text


func on_contract_result():
	if not econ.career.pending_notice.is_empty():career_journal.queue_notice(econ.career.pending_notice)

func menu(id:String):
	ui.summary.hide();ui.shade.hide();ui.wallet.get_parent().hide()
	career_journal.close_page()
	if id=="start":career_journal.reset_receipts()
	if not active and id != "settings" and voyage_music.engaged:
		voyage_music.leave()
	title_theme.set_title(id == "start" or (id == "settings" and not active and not voyage_music.engaged), id == "start")
	inventory.hide();preferences.hide();journal_shade.visible=id=="settings"
	page=id;charts=false;desk.frame.hide();Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if id in career_journal.PAGES:
		journal_shade.show();ui.menu.hide();ui.hud.hide();ui.map_panel.hide()
		career_journal.show_tab(id);return
	if id=="settings":
		ui.menu.hide();ui.hud.hide();ui.map_panel.hide()
		preferences.show_section(preferences.section)
		return
	ui.show_menu(id,valid_save(),inspecting,false,roll,low,muted)

func open_inventory() -> void:
	journal_shade.show()
	inventory_from_desk = page == "desk"
	if inventory_from_desk:
		desk.frame.hide()
	page = "inventory"
	ui.hud.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	inventory.aboard=not ashore
	inventory.equip_key=angling.keys.label(angling.keys.EQUIP)
	inventory.open(econ)

func close_inventory() -> void:
	journal_shade.hide()
	if inventory_from_desk:
		inventory.hide()
		open_desk(journal_page)
	else:
		resume()

func use_provision(is_food: bool) -> void:
	var previous: int = econ.food if is_food else econ.water
	var result: String = econ.consume(is_food)
	if previous != (econ.food if is_food else econ.water) and not inspecting:
		write_save()
	if page == "inventory":
		inventory.refresh(econ, result)
	else:
		ui.message(result)

func choose_music(index: int):
	if not active:
		menu_song = index
	title_theme.set_title(false)
	voyage_music.select_track(index)

func skip_music():
	var from_index: int = voyage_music.requested if voyage_music.requested >= 0 else voyage_music.current
	choose_music(voyage_music.next_index(from_index))

func resume():
	career_journal.close_page()
	title_theme.set_title(false)
	if active and not voyage_music.engaged:
		if menu_song >= 0:
			voyage_music.select_track(menu_song)
		else:
			voyage_music.restore(saved_song)
	if active:
		menu_song = -1
	journal_shade.hide()
	preferences.hide()
	galley.hide_menu()
	supply_chest.hide()
	inventory.hide()
	page="";charts=false;desk.frame.hide();ui.map_panel.hide();ui.play();Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
func menu_cmd(cmd:String):
	if active and cmd=="tackle" and page=="pause":outfitter.open(false);return
	if active and page=="pause" and cmd in ["inventory","manifest","chart"]:
		resume()
		if cmd=="inventory":open_inventory()
		elif cmd=="manifest":open_desk("manifest")
		else:chart()
		return
	if active and cmd in career_journal.PAGES:menu(cmd);return
	if cmd=="load_list":
		menu("load_list")
		var options:OptionButton=ui.options.get_node("SavedVoyages")
		for path in profiles.list_paths([SAVE,SAVE+".bak",AMERICAS_SAVE,AMERICAS_SAVE+".bak",ATLANTIC,ATLANTIC+".bak",PREVIOUS,PREVIOUS+".bak"]):
			var c:=ConfigFile.new()
			if c.load(path)!=OK or c.get_value("meta","version",0) not in [2,3]:continue
			var category:="Career"
			var base:String=path.get_file()
			if base.ends_with(".bak"):category="Backup"
			if base.begins_with("auto-"):category="Autosave"
			if base.begins_with("manual-"):category="Manual"
			var stamp:=Time.get_datetime_string_from_unix_time(FileAccess.get_modified_time(path),true)
			var summary:String=c.get_value("meta","caption","")
			if summary=="":
				var trade:Dictionary=c.get_value("world","trade",{})
				summary="%s · %s · %d silver"%[Fleet.NAMES[int(trade.get("hull",0))],atlas.ports[int(c.get_value("ship","last_port",0))].name,int(trade.get("money",0))]
			options.add_item("%s · %s UTC · %s"%[category,stamp,summary])
			options.set_item_metadata(options.item_count-1,path)
		return
	if cmd=="load_selected":
		var pick:OptionButton=ui.options.get_node("SavedVoyages")
		if pick.selected>=0 and read_save(pick.get_item_metadata(pick.selected)):
			inspecting=false
			active=true
			resume()
		return
	if cmd.begins_with("begin/"):
		inspecting=false;new_game(int(cmd.get_slice("/",1)));return
	if cmd=="environment":
		menu("environment");return
	if cmd.begins_with("dusk/"):
		inspecting=true;new_game(int(cmd.get_slice("/",1)),ocean.surface_weather.FAIR);clock=19000.;go_ashore()
		ui.message("Evening waterfront • Walk the gangplank to board.");return
	if cmd.begins_with("church/"):
		var which:=int(cmd.get_slice("/",1))
		inspecting=true;new_game(which,ocean.surface_weather.FAIR);go_ashore()
		var landmark=atlas.ports[which].city.markers[-1]
		var view:Array=atlas.ports[which].city.environment_view
		foot=Vector2(view[0],view[1]);ocean.stream_at(atlas.at(which,foot))
		var aim:=Vector2(landmark[2],landmark[3]+13.)-foot
		yaw=atan2(aim.x,-aim.y);pitch=.28
		clock=6.*86400.+36000.-50976.-8.
		ui.message(str(landmark[0])+" • Sunday bells in eight seconds.");return
	if cmd=="beacon" or cmd=="offshore":
		inspecting=true;new_game(15 if cmd=="beacon" else 0,ocean.surface_weather.FAIR)
		tied=false;anchored=false
		if cmd=="beacon":
			var site:Vector2=ocean.life.LIGHT_SITE
			p=site+Vector2(86.,62.);heading=atan2(site.x-p.x,p.y-site.y)+1.13;clock=16130.;set_dest(15)
		else:
			var route:PackedVector2Array=atlas.route(0,15)
			for i in range(2,route.size()-1):
				var candidate:Vector2=route[i]
				if candidate.distance_to(atlas.ports[atlas.nearest(candidate)].p)>2800. and atlas.height_at(candidate)<-10.:
					p=candidate;var dir:=route[i+1]-p;heading=atan2(dir.x,-dir.y);break
			ocean.life.next_dolphins=3.;ocean.life.next_whale=48.
		deck=helm_position();yaw=-1.13 if cmd=="beacon" else 0.;pitch=.09 if cmd=="beacon" else -.015;ocean.stream_at(p)
		ui.message("Boston Light • Entrance to Boston Harbor" if cmd=="beacon" else "Offshore wildlife visit • Keep watch ahead and abeam.");return
	if cmd=="inspect":
		menu("inspect");return
	if cmd.begins_with("ocean_trial/"):
		var id=int(cmd.get_slice("/",1))
		if id<4 or id>6:return
		var spec=preload("res://art/atlantic_fleet/ships.json").data[Fleet.KINDS[id]]
		inspecting=true;new_game(int(spec.port),ocean.surface_weather.FAIR,id)
		ui.message(str(spec.name)+" • F casts off. E leaves the helm. At the hatch, V opens the doors.");return
	if cmd=="merchant_trial":
		inspecting=true;new_game(14,ocean.surface_weather.FAIR,3)
		ui.message("New York • F casts off. E leaves the helm. The cabin door is between the quarterdeck stairs.");return
	if cmd=="ketch_trial":
		inspecting=true;new_game(11,ocean.surface_weather.FAIR,2)
		ui.message("Charles Town • F casts off. V opens the ketch’s hatch when you reach it.");return
	if cmd=="shallop_trial":
		inspecting=true;new_game(15,ocean.surface_weather.FAIR,1)
		ui.message("Boston waterfront • F to cast off in the shallop. Escape returns to the journal.")
		return
	if cmd=="night_visit":
		inspecting=true;new_game(0,ocean.surface_weather.WET)
		clock=18200.;ui.message("Port Royal after dark • E leaves the helm. Walk the gangplank to shore.");return
	if cmd=="rain_visit":
		inspecting=true;new_game(0,ocean.surface_weather.WET);go_ashore()
		ui.message("Rain at Port Royal • Walk the quay or look down beside the pier.");return
	if cmd.begins_with("visit/"):
		inspecting=true;new_game(int(cmd.get_slice("/",1)));go_ashore();ui.message("Port visit • Escape returns to the journal. F12 saves a photo.");return
	match cmd:
		"fish_keys":angling.keys.menu()
		"charter":menu("charter")
		"begin":inspecting=false;new_game()
		"continue":
			inspecting=false
			if read_save():
				active=true
				resume()
				if econ.cargo_notice!="": ui.message(econ.cargo_notice)
		"resume":resume()
		"settings":menu("settings")
		"back":menu("pause" if active else "start")
		"save":
			var ok=write_save("manual");resume();ui.message("Voyage saved" if ok else "Could not write save")
		"title":
			if inspecting or write_save():active=false;inspecting=false;p=Vector2.ZERO;tied=true;ashore=false;menu("start")
		"quit":
			if active:write_save()
			get_tree().quit()
func new_game(start_port:=0,arrival_climate:=-1,start_hull:=0):
	if not inspecting and not profiles.allocate():
		menu("start")
		ui.message("Could not create a new career.")
		return
	next_auto_ms=Time.get_ticks_msec()+1800000
	played_seconds=0.
	panama.reset();inland.reset();offshore.reset()
	ui.chart.marks.clear()
	ui.chart.has_view=false
	saved_song = {}
	water_drift.restore(PackedFloat64Array())
	ocean.wind_sea.restore({})
	sea_work.hook.reset();sea_work.clear_cask()
	ocean.life.reset_visit()
	econ=Economy.new();econ.contract_resolved.connect(on_contract_result);econ.initialize(atlas);econ.hull=start_hull;traffic.econ=econ
	traffic.setup(atlas,econ)
	last_port=start_port;p=atlas.ports[start_port].p;foot=Harbor.PIER;heading=float(atlas.ports[start_port].angle);yaw=-.35;pitch=-.12
	speed=0.;turn=0.;sail=.48;trim=.42;heel=0.;tied=true;ashore=false;helm=true;anchored=false;station="";storm=.03;clock=0.;active=true
	start_weather(arrival_climate)
	deck_wetness=ocean.surface_weather.sample(p).y
	below=false;below_at=Vector2.ZERO;town_last=-1;build_ship();snap_berth();set_dest(1 if start_port==0 else (start_port-1 if start_port>=50 else 0));resume();angling.saved_equipment();econ.make_board(start_port);econ.remember(start_port,clock);write_save();ui.message("E to leave the helm, then walk the gangplank. Follow the quay signs to the shipping office.")
func valid_save()->bool:
	for f in profiles.list_paths([SAVE,SAVE+".bak",AMERICAS_SAVE,AMERICAS_SAVE+".bak",ATLANTIC,ATLANTIC+".bak",PREVIOUS,PREVIOUS+".bak"]):
		var cfg=ConfigFile.new()
		if cfg.load(f)==OK and cfg.get_value("meta","version",0) in [2,3]:return true
	return false
func write_save(kind:="resume")->bool:
	if not active or inspecting:return false
	stow.snapshot()
	var c=ConfigFile.new();c.set_value("meta","version",3);c.set_value("meta","wind_model",3);c.set_value("meta","world_atlas",1)
	for k in SAVE_FIELDS:c.set_value("ship",k,get(k))
	c.set_value("world","panama",panama.snapshot())
	c.set_value("world","inland_locks",inland.snapshot())
	c.set_value("world","offshore",offshore.snapshot())
	c.set_value("ship","lookout",[lookout.chosen,lookout.progress])
	c.set_value("ship","frost",frost.state())
	c.set_value("ship","hatch_open",passage.hatch_open)
	c.set_value("ship","walk_passage",passage.route)
	c.set_value("ship","walk_progress",passage.progress)
	c.set_value("ship","walk_lane",passage.lane)
	c.set_value("ship","sail_tack",vessel.tack)
	c.set_value("ship","push_off_velocity",push_off_velocity)
	c.set_value("ship","deck_wetness",deck_wetness)
	if vessel.ocean_rig:c.set_value("ship","aft_cabin",vessel.ocean_rig.in_cabin)
	if vessel.merchant:c.set_value("ship","merchant_cabin",vessel.merchant.in_cabin)
	c.set_value("audio", "voyage_music", voyage_music.snapshot())
	c.set_value("navigation","marks",ui.chart.marks)
	c.set_value("navigation","focus",ui.chart.focus_point)
	c.set_value("navigation","zoom",ui.chart.zoom)
	c.set_value("navigation","viewed",ui.chart.has_view)
	c.set_value("world","wind_sea",ocean.wind_sea.snapshot())
	c.set_value("world","water_drift",water_drift.snapshot())
	weather.advance(0.,clock)
	c.set_value("world","forge_surface",weather.snapshot())
	c.set_value("world","trade",econ.state());c.set_value("world","traffic",traffic.ships);c.set_value("world","traffic_state",traffic.snapshot())
	c.set_value("meta","played_seconds",played_seconds)
	var nearest:=int(atlas.nearest(p))
	var location:String=atlas.ports[nearest].name if tied else "At sea near "+str(atlas.ports[nearest].name)
	var date:=Time.get_datetime_dict_from_unix_time(floori((weather.world.utc(clock)-2440587.5)*86400.+longitude_seconds()))
	var stamp:=" · %d/%d %02d:%02d"%[date.month,date.day,date.hour,date.minute]
	c.set_value("meta","caption","%s · %s → %s · %d silver%s · %dh %02dm sailed"%[Fleet.NAMES[econ.hull],location,atlas.ports[dest].name,econ.money,stamp,int(played_seconds)/3600,(int(played_seconds)/60)%60])
	return profiles.store(c,kind)
func read_save(selected:="")->bool:
	sea_work.hook.reset()
	ocean.life.reset_visit()
	var paths:Array=[selected] if selected!="" else profiles.resume_paths([SAVE,SAVE+".bak",AMERICAS_SAVE,AMERICAS_SAVE+".bak",ATLANTIC,ATLANTIC+".bak",PREVIOUS,PREVIOUS+".bak"])
	for path in paths:
		var c=ConfigFile.new()
		if c.load(path)!=OK or c.get_value("meta","version",0) not in [2,3]:continue
		if path in [SAVE,SAVE+".bak",AMERICAS_SAVE,AMERICAS_SAVE+".bak"] and not c.has_section_key("meta","world_atlas") and not inspecting:
			var original:="user://americas-before-forge-1.4.cfg"
			if not FileAccess.file_exists(original):
				var outpath:=ProjectSettings.globalize_path(original)
				if DirAccess.copy_absolute(ProjectSettings.globalize_path(path),outpath+".tmp")!=OK or FileAccess.get_sha256(path)!=FileAccess.get_sha256(original+".tmp") or DirAccess.rename_absolute(outpath+".tmp",outpath)!=OK:
					push_warning("Could not preserve pre-1.4 weather backup. The normal rolling save is still in use.")
		if not inspecting and not c.get_value("world","trade",{}).get("seafaring",{}).get("gear",{}).has("angler") and not profiles.backup_inventory(path):
			ui.message("Could not back up this career. Its original save is intact.")
			return false
		career_journal.reset_receipts()
		profiles.on_load(path)
		next_auto_ms=Time.get_ticks_msec()+1800000
		played_seconds=c.get_value("meta","played_seconds",0.)
		var recording = c.get_value("audio", "voyage_music", {})
		saved_song = recording if recording is Dictionary else {}
		for k in SAVE_FIELDS:set(k,c.get_value("ship",k,get(k)))
		econ.now=clock
		econ.inventory_slots.recovery_port=last_port
		econ.restore(c.get_value("world","trade",{}));traffic.ships=c.get_value("world","traffic",[])
		panama.restore(c.get_value("world","panama",{}))
		inland.restore(c.get_value("world","inland_locks",{}))
		offshore.restore(c.get_value("world","offshore",{}))
		var migrated=c.get_value("meta","version",0)==2
		if migrated:migrate_world()
		traffic.restore_local(c.get_value("world","traffic_state",{}),p)
		ocean.wind_sea.restore(c.get_value("world","wind_sea",{}))
		water_drift.restore(c.get_value("world","water_drift",PackedFloat64Array()))
		var saved_weather:Dictionary=c.get_value("world","forge_surface",{})
		if not saved_weather.has("world") and not inspecting:
			var backup:="user://atlantic-before-forge-1.3.cfg"
			if not FileAccess.file_exists(backup):
				if DirAccess.copy_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(backup))!=OK:
					push_warning("Could not create the pre-weather migration save backup.")
		weather.restore(saved_weather,seed_weather,clock,storm)
		deck_wetness=clampf(c.get_value("ship","deck_wetness",ocean.surface_weather.sample(p).y),0.,1.)
		ocean.reset_presentation()
		update_weather(0.)
		if econ.check_old_layout and not inspecting and not FileAccess.file_exists("user://atlantic-before-0.4.23.cfg"):
			DirAccess.copy_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path("user://atlantic-before-0.4.23.cfg"))
		var old=deck;build_ship();frost.restore(c.get_value("ship","frost",{}));deck=old
		station=""
		var saved_lookout:Array=c.get_value("ship","lookout",[-1,0.])
		if not ashore and not below and not helm and int(saved_lookout[0])>=0 and int(saved_lookout[0])<lookout.ways.size():
			lookout.chosen=int(saved_lookout[0])
			lookout.progress=clampf(saved_lookout[1],0.,1.)
			station="lookout"
		angling.saved_equipment()
		passage.restore(c)
		if vessel.ocean_rig:vessel.ocean_rig.in_cabin=not (helm or below or ashore) and deck.y>=5.*vessel.ocean_rig.scale.z and c.get_value("ship","aft_cabin",false)
		if vessel.merchant:vessel.merchant.in_cabin=not (helm or below or ashore) and deck.y>=5. and c.get_value("ship","merchant_cabin",false)
		if vessel.cargo_rig:
			if below:below_at=interior.walk_aisle(below_at,Vector2.ZERO)
			elif helm:deck=helm_position()
			else:deck=vessel.cargo_rig.restore_footing(deck)
		ui.chart.home=last_port
		ui.chart.marks=c.get_value("navigation","marks",PackedVector2Array())
		ui.chart.focus_point=c.get_value("navigation","focus",p)
		ui.chart.zoom=clampf(c.get_value("navigation","zoom",.024),.0008,8.)
		ui.chart.has_view=c.get_value("navigation","viewed",false)
		vessel.tack=c.get_value("ship","sail_tack",0.);set_dest(dest)
		ocean.stream_at(p);restore_dock_clearance();dirty_loads=true;town_last=-1
		if ashore:
			var saved_port = ocean.harbors.get(last_port)
			if saved_port: foot = saved_port.recover_inland_foot(foot)
		navigation_remainder = Vector2.ZERO
		push_off_velocity = Vector2.ZERO
		if not tied and not anchored and not ashore:
			if c.has_section_key("ship","push_off_velocity"):
				push_off_velocity = c.get_value("ship","push_off_velocity")
			elif absf(speed)<.15 and at_working_berth():
				start_push_off()
		return true
	return false
func migrate_world():
	# Keep the existing career and project ongoing passages onto the new sailing course.
	var old=JSON.parse_string(FileAccess.get_file_as_string("res://data/old_routes.json"))
	if tied:
		snap_berth()
		if ashore:foot=Harbor.PIER
	elif dest!=last_port:
		var key="%d-%d"%[mini(dest,last_port),maxi(dest,last_port)]
		var former=PackedVector2Array()
		for pt in old.routes[key]:former.append(Vector2(pt[0],pt[1]))
		if last_port>dest:former.reverse()
		var distance=0.;var total=0.;var nearest=INF
		for i in range(1,former.size()):
			var near=Geometry2D.get_closest_point_to_segment(p,former[i-1],former[i])
			if p.distance_to(near)<nearest:nearest=p.distance_to(near);distance=total+near.distance_to(former[i-1])
			total+=former[i].distance_to(former[i-1])
		var lane=atlas.route(last_port,dest);var remaining=distance/maxf(1.,total)*atlas.length_between(last_port,dest)
		for i in range(1,lane.size()):
			var leg=lane[i].distance_to(lane[i-1])
			p=lane[i-1].lerp(lane[i],clampf(remaining/maxf(.01,leg),0,1))
			if remaining<=leg:break
			remaining-=leg
	else:
		p=atlas.at(last_port,Vector2(30,0))
	for ship in traffic.ships:
		var key="%d-%d"%[mini(ship.a,ship.b),maxi(ship.a,ship.b)]
		var pts=old.routes[key];var total=0.
		for j in range(1,pts.size()):total+=Vector2(pts[j][0],pts[j][1]).distance_to(Vector2(pts[j-1][0],pts[j-1][1]))
		ship.s=clampf(ship.s/maxf(1,total),0,1)*atlas.length_between(ship.a,ship.b)
func open_desk(type:String):
	journal_shade.show()
	desk.clear_order()
	if tied:econ.remember(last_port,clock)
	desk.selling=false;desk.confirm_offer=-1;econ.now=clock
	journal_page=type;page="desk";Input.mouse_mode=Input.MOUSE_MODE_VISIBLE;ui.hud.hide();desk.display(type,last_port,econ,atlas)
	write_save()
func desk_cmd(cmd:String,val:Variant):
	if cmd=="tackle" and page=="desk" and journal_page=="shop":outfitter.open(true);return
	var msg=""
	if cmd in ["confirm_order","return_ship","collect_import"] and angling.bag.get("rods",[]).any(func(r):return not r.cast.is_empty()):
		ui.message("Bring in your fishing lines before exchanging ships.");return
	if cmd in ["refit","hull","return_ship","service"]:return
	if cmd in ["quote","cancel_order","confirm_order"]:
		if page!="desk" or journal_page!="yard" or not tied:return
		if cmd=="quote":desk.quote(last_port,econ,val[0],val[1])
		elif cmd=="cancel_order":desk.clear_order()
		else:
			if not desk.order_valid(last_port,econ,atlas):return
			cmd=desk.order_type;val=desk.order_hull;desk.clear_order()
	match cmd:
		"close":resume();return
		"tab":desk.clerk_tab=val
		"review_offer":desk.confirm_offer=int(val)
		"cancel_offer":desk.confirm_offer=-1
		"market_tab":desk.selling=bool(val)
		"market_clear":pass
		"checkout":
			if journal_page=="shop":msg=desk.Market.checkout(econ,last_port,desk.selling,desk.basket())
		"book_page":
			if val in ["catalog","yard"] and journal_page not in ["catalog","yard"]:return
			journal_page=val;desk.catalog_hull=-1;desk.source_yard=-1
		"catalog_hull":desk.catalog_hull=val;desk.source_yard=-1
		"catalog_yard":desk.source_yard=val
		"order_import":
			if journal_page=="catalog":msg=Ledger.order(self,val[0],val[1])
		"collect_import":
			if journal_page=="catalog":msg=Ledger.collect(self)
		"recover":
			if journal_page=="recovery":msg=Ledger.rescue(self,true)
		"gear":msg=econ.trade_gear(val)
		"sell_fish":msg=econ.food_action(val,"sell",false,journal_page=="shop")
		"raw_food":
			if journal_page=="shop":msg=econ.buy_ingredient(val)
		"sign":
			desk.confirm_offer=-1
			msg=econ.accept(val)
			var signed_job=econ.job(econ.chosen)
			if signed_job!=null and signed_job.dest>=0 and econ.lots.size()==1:set_dest(signed_job.dest)
		"buy":msg=econ.buy(last_port,val)
		"water","food":msg=econ.provision(cmd=="food")
		"refit":msg=econ.refit()
		"hull","return_ship":
			if not stow.bodies.is_empty() or econ.carry_id!="" or econ.transit_count()>0:
				desk.caption.text="Set your freight ashore before changing ships.";return
			var old=econ.hull;msg=econ.return_merchant_ship() if cmd=="return_ship" else econ.exchange(val)
			if old!=econ.hull:
				if cmd=="hull":econ.builder=preload("res://world/yards.gd").made(atlas.ports[last_port].name,econ.hull)
				econ.stow_for_exchange(last_port);build_ship();snap_berth()
		"abandon_review":desk.abandon_choice=val
		"abandon_cancel":desk.abandon_choice=-1
		"abandon_confirm":
			if journal_page=="manifest" and desk.abandon_choice==val:msg=econ.abandon(val)
			desk.abandon_choice=-1
		"choose":econ.chosen=val;msg="Selected package for handling."
	if msg!="":
		stow.sync()
		if not write_save() and not inspecting:msg="Could not save. Check your balance and save again before leaving."
		dirty_loads=true
	if tied:econ.remember(last_port,clock)
	desk.display(journal_page,last_port,econ,atlas)
	if msg!="":desk.caption.text=msg
func chart():
	if charts:resume();return
	survey_log(dest)
	page="chart";charts=true;ui.hud.hide();ui.map_panel.show();Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	refresh_distance()
	var ch=ui.chart;ch.vessel=p;ch.heading=heading
	if not ch.has_view:
		ch.focus_point=p
		ch.zoom=2.5 if tied else .024
		ch.has_view=true
	ch.queue_redraw()
func _input(e:InputEvent):
	if active and page=="" and is_instance_valid(frost) and frost.armed and e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_LEFT:
			var kg:float=frost.strike()
			if kg>0.:ui.message("Ice knocked free · "+Weight.grams(kg*1000.));write_save()
			get_viewport().set_input_as_handled();return
		if e.button_index==MOUSE_BUTTON_RIGHT:
			frost.put_away();get_viewport().set_input_as_handled();return
	if not is_instance_valid(ui.status):return
	var raw:=e
	if preferences.capture_keyboard(e):get_viewport().set_input_as_handled();return
	if page!="fish_keys":e=preferences.translated(e)
	if wheel_sheet(e) or (mount_lamps.game and mount_lamps.input(e)):
		get_viewport().set_input_as_handled();return
	if active and page=="" and econ.carry_id!="" and e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		stow.hand_distance=clampf(stow.hand_distance+(.10 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -.10),.72,2.45)
		get_viewport().set_input_as_handled()
		return
	if sea_work.game and sea_work.hook.input(e):
		get_viewport().set_input_as_handled();return
	if angling.input(raw):
		get_viewport().set_input_as_handled();return
	if e is InputEventKey and e.pressed and not e.echo:
		var k=e.physical_keycode
		if k==KEY_F11:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN);return
		if k==KEY_F3:
			fps=not fps;preferences.put("Show frame rate",fps);preferences.persist()
			if page=="settings" and preferences.section=="Graphics":preferences.show_section("Graphics")
		if k==KEY_ESCAPE:
			if page=="tackle":outfitter.close()
			elif page == "inventory":close_inventory()
			elif page in career_journal.PAGES:menu("pause")
			elif page=="fish_keys":menu("settings")
			elif page in ["desk","chart","pause","grill","chest"]:resume()
			elif page=="" and active:menu("pause")
			else:menu("pause" if active else "start")
			get_viewport().set_input_as_handled();return
		if page=="inventory" and raw.is_action_pressed(angling.keys.EQUIP):
			inventory.fishing_requested.emit()
			get_viewport().set_input_as_handled()
			return
		if page == "inventory" and k == KEY_I:
			close_inventory()
			get_viewport().set_input_as_handled()
			return
		if page == "desk" and k == KEY_I:
			open_inventory()
			get_viewport().set_input_as_handled()
			return
		if charts and k==KEY_M:resume();return
		if page!="":return
		if sea_work.candle_input(k):
			get_viewport().set_input_as_handled();return
		if active and page=="" and k>=KEY_1 and k<=KEY_9:
			inventory.quick_use(self,k-KEY_1)
			get_viewport().set_input_as_handled();return
		if passage.route!=passage.FREE and k in [KEY_F,KEY_E,KEY_V,KEY_G,KEY_X]:return
		if station=="lookout" and k in [KEY_F,KEY_E,KEY_V,KEY_G,KEY_X]:return
		if k==KEY_F and active and (panama.take() or inland.take()):return
		if k==KEY_X and (panama.active() or inland.cycling()):return
		if k==KEY_F and active and lookout.board():return
		if k==KEY_F and active:
			var supply:Dictionary=stow.pick_target() if econ.carry_id=="" else {}
			if supply.has("equipment"):
				if supply.equipment=="chest":supply_chest.open(supply)
				elif supply.equipment=="cask":ui.message(stow.Supplies.drink(econ,supply));write_save()
				else:
					if not econ.inventory_slots.accepts(econ,{"lantern" if supply.equipment=="lantern" else "candles":1}):ui.message("Inventory full. The item stays where it is.");return
					stow.pack_supply(supply);ui.message("Returned to your bag.");write_save()
				return
			var salvage:Dictionary=stow.salvage_target()
			if not salvage.is_empty():
				ui.message(econ.open_drift_cask(salvage));stow.sync();dirty_loads=true;write_save();return
		if k==KEY_F and galley.target():
			galley.open();return
		if k==KEY_T and econ.carry_id!="" and econ.packages[econ.carry_id].kind in ["Barrel","Crate"]:
			var item:Dictionary=econ.packages[econ.carry_id]
			item["tipped"]=absf(cos(float(item.get("roll",0.))))>.7
			item["pitch"]=0.
			item["roll"]=PI*.5 if item.tipped else 0.
			return
		match k:
			KEY_M:chart()
			KEY_V:passage.toggle_hatch()
			KEY_I:
				open_inventory()
				get_viewport().set_input_as_handled()
			KEY_J:open_desk("manifest")
			KEY_F:interact()
			KEY_E:toggle_walk()
			KEY_G:handle_cargo(1)
			KEY_X:
				if not tied and not ashore:
					if speed>2.1 and not anchored:ui.message("Reduce sail and slow below 4 kn to set the anchor.")
					else:anchored=not anchored;push_off_velocity=Vector2.ZERO;navigation_remainder=Vector2.ZERO;ui.message("Anchor set" if anchored else "Anchor weighed")
			KEY_F5:ui.message("Voyage saved" if write_save("manual") else "Could not write save")
			KEY_H:menu("settings")
	if active and page=="" and e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
		if passage.route==passage.FREE and passage.aiming_at_door():
			passage.toggle_hatch()
			get_viewport().set_input_as_handled()
			return
	if e is InputEventMouseMotion and page=="":
		yaw=wrapf(yaw+e.relative.x*.0024*float(preferences.value("Horizontal look",100))/100.,-PI,PI);pitch=clampf(pitch-e.relative.y*.0022*float(preferences.value("Vertical look",100))/100.,-1.32,1.3)
func toggle_walk():
	if below or ashore:return
	if station!="":station="";return
	if helm:helm=false;deck=helm_position();ui.message("Free deck. Return to the stern and press E to steer.")
	elif not in_aft_cabin() and econ.carry_id=="" and deck.distance_to(helm_position())<2.1:helm=true;yaw=0.;deck=helm_position()
	else:ui.message("Walk aft to the tiller.")
func in_aft_cabin()->bool:
	return (vessel.merchant and vessel.merchant.in_cabin) or (vessel.ocean_rig and vessel.ocean_rig.in_cabin)
func go_ashore():
	if vessel.ocean_rig:vessel.ocean_rig.in_cabin=false
	if vessel.merchant:vessel.merchant.in_cabin=false
	if angling.equipped:angling.put_away(false)
	ashore=true;helm=false;station="";foot=Harbor.PIER;yaw=-PI/2.;pitch=-.10;ui.message("Follow the quay to the shipping office.");hud();write_save()
func berth_pose(id:int)->Vector2:
	# Use the nearer of the two parallel headings and the side facing the piles.
	var angle:float=atlas.ports[id].angle
	var reversed:=absf(angle_difference(heading,angle))>PI*.5
	var beam:float=dock_contact.starboard_side if reversed else dock_contact.port_side
	return Vector2(-2.25+.115+beam+dock_contact.FENDER+.10,PI if reversed else 0.)

func snap_berth():
	push_off_velocity = Vector2.ZERO
	navigation_remainder = Vector2.ZERO
	dock_contact.select_hull(econ.hull)
	var pose:=berth_pose(last_port)
	p=atlas.at(last_port,Vector2(pose.x,0.))
	heading=wrapf(float(atlas.ports[last_port].angle)+pose.y,-PI,PI)

func restore_dock_clearance():
	if tied:
		snap_berth()
		return
	var id:int=atlas.nearest(p)
	var harbor=ocean.harbors.get(id)
	if not harbor:return
	var local:Vector2=atlas.local_at(id,p)
	var angle:float=heading-atlas.ports[id].angle
	if dock_contact.sweep(harbor,local,angle,local,angle).is_empty():return
	# A save from the earlier centre-point check may already be inside a pier.
	for radius in range(1,201):
		for i in 16:
			var candidate:=local+Vector2.RIGHT.rotated(i*TAU/16.)*float(radius)*.5
			var world:Vector2=atlas.at(id,candidate)
			if atlas.height_at(world)>=-.6:continue
			if dock_contact.sweep(harbor,candidate,angle,candidate,angle).is_empty():
				p=world;speed=0.;turn=0.
				return
	last_port=id;snap_berth();speed=0.;turn=0.
func at_working_berth() -> bool:
	var local := atlas.local_at(last_port,p)
	var face := berth_pose(last_port).x
	return absf(local.x-face)<.85 and absf(local.y)<14.

func start_push_off():
	# Cast the hull off the fenders. This momentum decays and uses the same
	# depth and swept-hull contact checks as movement under sail.
	var outward := Vector2.RIGHT.rotated(atlas.ports[last_port].angle)
	push_off_velocity = outward * clampf(.92 + dock_contact.reach*.016, 1.0, 1.25)

func interact():
	if below:return
	if ashore:
		if tied and foot.distance_to(passage.pier_end)<2.:
			ui.message("Walk up the gangplank to board.");return
		for pair in [[atlas.service_at(last_port,"office"),"clerk"],[atlas.service_at(last_port,"shop"),"shop"],[atlas.service_at(last_port,"yard"),"yard"]]:
			if foot.distance_to(pair[0])<4.9:open_desk(pair[1]);return
		ui.message("Visit the signed office, merchant or shipyard. G handles freight.");return
	if station!="":station="";return
	if not helm and not tied:
		if in_aft_cabin():return
		if deck.distance_to(Vector2(0,-float(Fleet.LENGTH[econ.hull])*.13))<2.:station="halyard"
		elif deck.distance_to(Vector2(.7,stern()-.45))<1.7:station="sheet"
		return
	if tied:
		if not helm:
			if econ.carry_id=="" and not in_aft_cabin() and deck.distance_to(helm_position())<2.1:
				toggle_walk()
				ui.message("At the helm. F casts off.")
			return
		Ledger.depart(self)
		tied=false;anchored=false;start_push_off()
		ui.message("Lines clear. W raises sail. A/D steer; Q/R trim the sheet.")
		write_save();return
	closest=atlas.nearest(p)
	if p.distance_to(atlas.ports[closest].p)>21.:ui.message("Bring the ship alongside the T-shaped quay.");return
	if speed>2.1:ui.message("Ease down below 4 kn to make fast.");return
	var harbor=ocean.harbors.get(closest)
	if not harbor:return
	var local:Vector2=atlas.local_at(closest,p)
	var pose:=berth_pose(closest)
	var angle:float=heading-atlas.ports[closest].angle
	if not dock_contact.sweep(harbor,local,angle,Vector2(pose.x,0.),pose.y).is_empty():
		ui.message("Approach the outer face of the T-shaped pier and turn alongside.")
		return
	tied=true;anchored=false;last_port=closest;speed=0.;turn=0.;sail=.12;heel=0.;snap_berth()
	Ledger.arrive(self)
	var landed:int=stow.land_old_freight(true) if econ.transit_count()>0 else 0
	dirty_loads=true
	econ.make_board(last_port);econ.remember(last_port,clock);set_dest(dest);write_save("auto")
	ui.message(econ.cargo_notice if landed else "Made fast at "+str(atlas.ports[last_port].name)+". E to leave the helm, then walk ashore.")
func handle_cargo(_count:int):
	var contract:Variant=null
	if econ.packages.has(econ.carry_id):
		var held:Dictionary=econ.packages[econ.carry_id]
		if held.has("lot"):contract=econ.job(held.lot)
	var message:String
	if sea_work.at_barrel():
		message=sea_work.recover()
	else:
		message=stow.handle()
	dirty_loads=true
	var completed:bool=contract!=null and not contract.private and contract.done==contract.qty
	if not write_save("auto" if completed else "resume"):message+=" · Could not write save."
	ui.message(message)

func key(k:Key)->float:return 1. if page not in ["chart","inventory","chest"] and preferences.held(k) else 0.
func walk(dt:float):
	var d=Vector2(key(KEY_D)-key(KEY_A),key(KEY_S)-key(KEY_W)).limit_length().rotated(yaw)
	apply_walk(d,dt)
func apply_walk(d:Vector2,dt:float):
	if is_instance_valid(frost):dt*=1.-.22*frost.exposure
	if passage.route!=passage.FREE:
		passage.step(d,dt)
		return
	var pace:float = 1.8 if below else 2.6
	if ashore:
		pace = 3.1 if econ.carrying()>=0 else 5.3 if key(KEY_SHIFT)>0 and minf(econ.hunger,econ.thirst)>10 else 3.7
	if passage.try_enter(d*dt*pace):
		passage.step(d,dt)
		return
	if below:
		if vessel.cargo_rig:
			below_at=interior.walk_aisle(below_at,d*dt*1.8);return
		below_at+=d*dt*1.8;below_at.x=clampf(below_at.x,-interior.width*.16,interior.width*.16);below_at.y=clampf(below_at.y,-interior.length*.4,interior.length*.4);return
	if ashore:
		var h=ocean.harbors.get(last_port)
		if h==null:return
		var delta=d*dt*pace
		for move in [Vector2(delta.x,0),Vector2(0,delta.y)]:
			if h.accessible(foot+move) and not h.person_blocks(foot+move,foot):foot+=move
	else:
		var working_rig=vessel.cargo_rig if vessel.cargo_rig else (vessel.shallop if vessel.shallop else vessel.sloop)
		if working_rig:
			var old:=deck
			deck=working_rig.deck_step(deck,d*dt*2.6,vessel.loose)
			if passage.hatch_open and passage.on_opening(deck) and not passage.on_opening(old):
				deck=old
			return
		deck+=d*dt*2.6
		var length:float=Fleet.LENGTH[econ.hull];var beam:float=Fleet.BEAM[econ.hull]
		deck.y=clampf(deck.y,-length*.39,length*.40)
		var lim=beam*.39*maxf(.25,sin((deck.y/length+.5)*PI))
		deck.x=clampf(deck.x,-lim,lim)
func start_weather(_arrival_climate:=-1):
	ocean.wind_sea.restore({})
	seed_weather=randi()
	weather.configure(seed_weather)
	ocean.reset_presentation()
	traffic.wind_cache.clear()
	update_weather(0.)

func update_weather(dt:float):
	ocean.surface_weather.advance(dt,clock)
	var deck_rain:float=ocean.surface_weather.sample(p).x
	var soak:=smoothstep(.022,.7,deck_rain)
	# Wet boards travel with the hull. After a shower they drain and dry gradually.
	var gain:=deck_rain*.07
	var loss:=lerpf(.0014,.0024,clampf(wind_speed/16.,0.,1.))*(1.-soak)
	if gain+loss>.00001:
		deck_wetness=lerpf(deck_wetness,gain/(gain+loss),1.-exp(-dt*(gain+loss)))
	RenderingServer.global_shader_parameter_set("voyage_deck_film",Vector2(deck_rain,deck_wetness))
	var sample=weather.conditions(p,clock)
	from=sample.bearing
	water_drift.advance(dt,from)
	wind_speed=sample.speed_mps
	ocean.wind_sea.advance(dt,sample.flow)
	gust_front=0.
	var observed:Vector2=atlas.at(last_port,foot) if ashore else p
	storm=ocean.surface_weather.sample(observed).x
	var local:Dictionary=weather.sampled(observed)
	if is_instance_valid(frost):frost.tick(dt,local)
	gust_front=local.instability
	ocean.bank_strength=local.cell.get("strength",0.)
	ocean.wind_bearing=from
	ocean.wind_speed_mps=wind_speed
	var forward=Vector2(sin(heading),-cos(heading))
	var airflow=forward*speed-sample.flow
	apparent_speed=airflow.length()
	apparent=wrapf(atan2(airflow.x,-airflow.y)-heading,-PI,PI)

const Ledger=preload("res://career/ledger.gd")
var ledger_tick:=0.
var frost
var last_p:=Vector2.ZERO
var last_deck:=Vector3.ZERO
var last_below:=Vector2.ZERO
var last_heading:=0.
var last_heel:=0.
var last_clock:=0.
var history_valid:=false
var apparent_speed:=0.
func _physics_process(dt:float):
	if active:
		last_p=p;last_heading=heading;last_clock=clock;last_heel=heel
		last_deck=Vector3(deck.x,deck_y(),deck.y);last_below=below_at
		history_valid=true
	if not active:return
	if page not in ["","grill","chart"] and not (panama.active() and page in ["inventory","chest"]):
		angling.pulling=false
		return
	econ.pantry.advance(dt)
	if page=="grill":galley.update_menu()
	clock+=dt
	econ.now=clock
	stow.step(dt)
	sea_work.step(dt)
	angling.step(dt)
	if econ.carry_id!="":stow.turn_held(dt,key(KEY_R)-key(KEY_Q),key(KEY_SHIFT)>0.,key(KEY_CTRL)>0.)
	collision_timer=maxf(0,collision_timer-dt)
	played_seconds+=dt
	if not inspecting and Time.get_ticks_msec()>=next_auto_ms:
		next_auto_ms=Time.get_ticks_msec()+1800000
		if not write_save("auto"):ui.message("Could not write the timed autosave.")
	if page=="" and not helm and station=="":
		var old_route:int=passage.route
		var old_deck:Vector2=deck
		var old_below:Vector2=below_at
		walk(dt)
		if old_route==passage.FREE and passage.route==passage.FREE and not ashore and (stow.blocks_walk(old_below if below else old_deck,below_at if below else deck,below) or (not below and galley.blocks_walk(old_deck,deck))):
			deck=old_deck;below_at=old_below
	if page=="" and station=="lookout":lookout.move(dt,key(KEY_W)-key(KEY_S))
	if helm or station=="halyard":sail=clampf(sail+(key(KEY_W)-key(KEY_S))*dt*(.43 if econ.coastal else .33),0.,1.)
	if helm or station=="sheet":trim=clampf(trim+(key(KEY_R)-key(KEY_Q))*dt*.43,0.,1.)
	update_weather(dt)
	panama.step(dt)
	inland.stream(p)
	inland.advance(dt)
	offshore.step(p,clock,muted)
	if not tied and not panama.active() and not inland.cycling():
		var a=absf(apparent)
		# A close-hauled sloop's speed polar is measured against true wind.
		# Boat speed already shifts the apparent wind used for sheet trim and heel.
		var drive:=SailResponse.drive(vessel.sloop!=null,a,absf(angle_difference(heading,from)))
		var efficiency=maxf(.06,1.-1.55*absf(clampf((a-.48)/2.58,0,1)-trim))
		var fill:float=stow.mass_fraction
		speed=SailResponse.speed_step(econ.hull,speed,wind_speed,drive,sail,efficiency,fill,dt,anchored)
		turn=lerpf(turn,(key(KEY_D)-key(KEY_A) if helm else 0.)*SailResponse.rudder(econ.hull,speed,fill),1.-exp(-dt*1.8))
		var next_heading:=wrapf(heading+turn*dt,-PI,PI)
		heel=lerpf(heel,stow.heel_response*sin(apparent)*drive*sail*clampf(.077*pow(wind_speed/6.3,1.55),.027,.23),1.-exp(-dt*1.5))
		var drift=Vector2(-sin(from),cos(from))*(wind_speed*.0095)
		# Larger hulls retain more lateral way while their stern swings clear.
		var lateral_decay := maxf(4.2, dock_contact.reach*.79)
		var decay := exp(-dt/lateral_decay)
		var travel:Vector2 = (Vector2(sin(next_heading),-cos(next_heading))*speed+drift)*dt
		travel += push_off_velocity*(lateral_decay*(1.-decay)) + navigation_remainder
		push_off_velocity *= decay
		var next:Vector2 = p+travel
		# Only carry rounding error, never unspent travel from a collision.
		navigation_remainder = Vector2.ZERO if anchored else travel-(next-p)
		advance_boat(p if anchored else next,next_heading)
		Ledger.movement(self,dt)
	ledger_tick+=dt
	if ledger_tick>=5.:
		ledger_tick=0.;Ledger.pulse(self)
	refresh_distance()
	econ.hunger=maxf(0,econ.hunger-dt*.011);econ.thirst=maxf(0,econ.thirst-dt*(.016+storm*.002));econ.advance(clock)
func advance_boat(to:Vector2,proposed_heading:float=NAN):
	var new_heading:float=heading if is_nan(proposed_heading) else proposed_heading
	if landmarks.contact(to,new_heading):
		stop_at_obstruction("Landmark structure ahead. Keep the fairway clear.");return
	if inland.contact(to,new_heading):
		stop_at_obstruction("Lock wall or closed gate. Check the chamber signal.");return
	if panama.blocked(to):
		stop_at_obstruction("Lock entrance · F to hand over the bow line at the helm");return
	to=atlas.world.wrap(to)
	if ice.blocked(p,to):
		stop_at_obstruction("Ice ahead. Steer clear.");return
	var outside:bool=to.y<atlas.world.ORIGIN.y+120. or to.y>atlas.world.ORIGIN.y+atlas.world.SIZE.y-120.
	if outside or atlas.height_at(to)>=-.6:
		to=p
		stop_at_obstruction("Chart boundary" if outside else "Shoaling water. Turn toward deeper water.")
	var id:int=atlas.nearest(to)
	var harbor=ocean.harbors.get(id)
	if not harbor:
		p=to;heading=new_heading
		return
	var start:Vector2=atlas.local_at(id,p)
	var end:Vector2=atlas.local_at(id,to)
	var angle:float=heading-atlas.ports[id].angle
	var next_angle:float=new_heading-atlas.ports[id].angle
	var hit:Dictionary=dock_contact.sweep(harbor,start,angle,end,next_angle)
	if hit.is_empty():
		p=to;heading=new_heading
		return
	# Steering away and sliding along the face must still work while alongside.
	if not is_equal_approx(next_angle,angle):
		if dock_contact.sweep(harbor,start,angle,start,next_angle).is_empty():
			heading=new_heading;angle=next_angle
		else:turn=0.
	if dock_contact.sweep(harbor,start,angle,end,angle).is_empty():
		p=to
		return
	var delta:=end-start
	var axis:Vector2=hit.axis
	var tangent:=delta.project(axis)
	var across:=delta-tangent
	var slides:=[tangent,across] if tangent.length_squared()>across.length_squared() else [across,tangent]
	for slide:Vector2 in slides:
		if slide.length_squared()<.0000001:continue
		var candidate:=start+slide
		if dock_contact.sweep(harbor,start,angle,candidate,angle).is_empty():
			var world:Vector2=atlas.at(id,candidate)
			if atlas.height_at(world)>=-.6:continue
			var final_local:=atlas.local_at(id,world)
			if not dock_contact.sweep(harbor,start,angle,final_local,angle).is_empty():continue
			p=world
			var bow := Vector2(sin(angle),-cos(angle))
			if absf(slide.normalized().dot(bow))>.35:
				return
			break
	stop_at_obstruction("Hull against the berth. Ease the sails or turn away.")

func stop_at_obstruction(message:String):
	speed*=.40
	if collision_timer<=0.:
		ui.message(message)
		collision_timer=7.

func _process(dt:float):
	present_frame(dt,Engine.get_physics_interpolation_fraction())

func present_frame(dt:float,fraction:float):
	if not is_instance_valid(ui.status):return
	var sighting:bool=active and page=="" and mount_lamps.selected<0 and not angling.equipped and not sea_work.hook.equipped and not angling.suppress_zoom and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	eye.fov=lerpf(eye.fov,42. if sighting else 73.,1.-exp(-dt*12.))
	ocean.coast.eye_height=eye.global_position.y
	ice.stream(p,atlas)
	var view=p if active else Vector2.ZERO;closest=atlas.nearest(view);ocean.shelter_at=atlas.ports[closest].p;ocean.stream_at(atlas.at(last_port,foot) if active and ashore else view)
	if not active:water_drift.advance(dt,ocean.wind_bearing)
	ocean.water_mat.set_shader_parameter("surface_drift_metres",water_drift.offset())
	var t=clock if active else Time.get_ticks_msec()*.001
	shift_frame(view)
	var f:=1.
	if history_valid and active and (clock-last_clock)>0. and (clock-last_clock)<.1 and last_p.distance_squared_to(p)<1.:
		f=clampf(fraction,0.,1.)
		t=lerpf(last_clock,clock,f)
	var course:=lerp_angle(last_heading,heading,f)
	var relative:=Vector2(chart_origin.x,chart_origin.z)
	var local_view:Vector2=(last_p-relative).lerp(view-relative,f) if f<1. else view-relative
	view=local_view+relative
	panama.draw(view,t,dt)
	inland.stream(view);inland.draw(dt);landmarks.stream(view)
	var h=ocean.wave(view,t,storm)-stow.draft_change
	var forward=Vector2(sin(heading),-cos(heading));var right=Vector2(-forward.y,forward.x)
	var roll_wave=atan((ocean.wave(view+right*1.6,t,storm)-ocean.wave(view-right*1.6,t,storm))/3.2)
	var pitch_wave=atan((ocean.wave(view+forward*3.,t,storm)-ocean.wave(view-forward*3.,t,storm))/6.)
	vessel.position=Vector3(local_view.x,h,local_view.y);vessel.rotation_order=EULER_ORDER_YXZ;vessel.rotation=Vector3(pitch_wave+stow.trim_angle,-course,roll_wave+lerpf(last_heel,heel,f)+stow.list_angle)
	passage.draw()
	ocean.water_mat.set_shader_parameter("shallop_from_world",vessel.global_transform.affine_inverse())
	if vessel.cargo_rig:
		vessel.cargo_rig.hatch_target=1.42 if active and passage.hatch_open else 0.
		vessel.cargo_rig.ground_tackle(dt,anchored,atlas)
	if vessel.sloop:vessel.sloop.hatch_target=1.43 if active and passage.hatch_open else 0.
	vessel.rudder_input=(key(KEY_D)-key(KEY_A)) if active and helm and page=="" else 0.
	preload("res://world/yards.gd").fly(vessel,apparent,apparent_speed,dt)
	vessel.animate(dt,trim,apparent,sail,t)
	interior.visible=active and (passage.door_rig!=null or below)
	eye.cull_mask=3 if active and below and passage.route==passage.FREE else 7 if interior.visible else 5
	if not active:
		var c=atlas.at(0,Vector2(31,24));var aim=atlas.at(0,Vector2(-29,-7));eye.position=Vector3(c.x,6.,c.y)-chart_origin;eye.look_at(Vector3(aim.x,4.0,aim.y)-chart_origin)
	elif station=="lookout" and lookout.chosen>=0:
		eye.position=lookout.eye()
		eye.global_basis=vessel.global_basis*Basis(Vector3.UP,-yaw)*Basis(Vector3.RIGHT,pitch)
	elif passage.route!=passage.FREE:
		eye.position=passage.eye_position()
		var frame:float=atlas.ports[last_port].angle if ashore else heading
		var deck_roll:float=(roll_wave+heel+stow.list_angle)*(.73 if roll else .1)
		var blend:float=passage.progress
		eye.rotation_order=EULER_ORDER_YXZ
		eye.rotation=Vector3(pitch+pitch_wave*(.65 if roll else .12)*(1.-blend),-frame-yaw,lerpf(deck_roll,roll_wave*.28 if passage.route==passage.STAIRS else 0.,blend))
	elif below:
		var step_below=last_below.lerp(below_at,f) if last_below.distance_to(below_at)<.5 else below_at
		eye.position=interior.to_global(Vector3(step_below.x,1.49,step_below.y));eye.rotation=Vector3(pitch,-heading-yaw,roll_wave*.28)
	elif ashore:
		var q=atlas.at(last_port,foot);var terrain=ocean.harbors.get(last_port)
		eye.position=Vector3(q.x,(terrain.floor_at(foot) if terrain else 1.44)+1.69,q.y)-chart_origin;eye.rotation=Vector3(pitch,-float(atlas.ports[last_port].angle)-yaw,0)
	else:
		var step_deck:=Vector3(deck.x,deck_y(),deck.y)
		if last_deck.distance_to(step_deck)<.5:step_deck=last_deck.lerp(step_deck,f)
		eye.position=vessel.to_global(step_deck+Vector3.UP*1.57)
		eye.rotation_order=EULER_ORDER_YXZ;eye.rotation=Vector3(pitch+pitch_wave*(.65 if roll else .12),-heading-yaw,(roll_wave+heel+stow.list_angle)*(.73 if roll else .1))
	# The camera and a bracket bolted to the ship must share its full rotation.
	# Keep horizon stabilization when the player selects reduced camera roll.
	if active and (roll or below) and not ashore and passage.route!=passage.GANGWAY:
		eye.global_basis=vessel.global_basis*Basis(Vector3.UP,-yaw)*Basis(Vector3.RIGHT,pitch)
	stow.draw_cargo()
	if page in ["","grill","chart"] or not active:
		traffic.schedule(dt if active else 0.,view,t,ocean,storm,eye)
		traffic.glide(dt)
	ocean.surface_weather.select_port(closest)
	ocean.rain.visible=not (active and (below or in_aft_cabin()))
	var port=ocean.harbors.get(last_port) if ashore else null
	var sheltered:bool=active and (below or in_aft_cabin() or (ashore and ((port and port.room_at(foot)!="") or page=="desk" and journal_page in ["clerk","shop","yard"])))
	var inland:=maxf(0.,-foot.x-float(atlas.ports[last_port].city.L)-3.) if ashore else 0.
	ocean.life.running=active and page in ["","grill","chart"]
	var chart_eye:=eye.global_position+chart_origin
	ocean.observe(chart_eye,active and page in ["","grill","chart"],sheltered,muted,dt,view if active and not ashore else Vector2.INF)
	ocean.update_world(t,storm,vessel.position+chart_origin,heading,speed,chart_eye,muted,not ashore,inland,sheltered,dt)
	ocean.life.deck_steps(below_at if below else deck,chart_eye,not ashore and not helm)
	mount_lamps.update(t)
	ship_lamps.illumination(-1. if active and econ.gear.lit else 1.,t)
	stow.update_hand()
	sea_work.draw(t)
	angling.draw(t)
	galley.draw(t)
	stow.set_paused(not active or page not in ["","grill","chart"])
	if dirty_loads or town_last!=closest:
		stow.sync()
		for id in ocean.harbors:ocean.harbors[id].show_loads(econ.lots,id,atlas.goods,atlas.ports,econ.packages,stow,econ.chosen)
		dirty_loads=false;town_last=closest
	ui.tick(dt);update_t-=dt
	if active and update_t<=0:update_t=.13;hud()
func geographic(at:Vector2)->Vector2:
	return ForgeVoyageMap.geographic(weather.chart.chart_metres(at))
func longitude_seconds()->float:
	return ForgeVoyageMap.geographic(weather.chart.chart_metres(p)).y*240.

func hud():
	write_hud()
	if not preferences.words.is_empty():ui.prompt.text=preferences.hint_keys(ui.prompt.text)
	ui.finish_hud(self)
func write_hud():
	var location=atlas.ports[closest].name if p.distance_to(atlas.ports[closest].p)<240 else "At sea"
	var weather_name="PREVAILING BREEZE" if weather.temperate_weight(p)>.25 else "TRADE WINDS"
	if ocean.surface_weather.cloud_cover()>.20:weather_name="CLOUDY"
	if weather.observation.get("precipitation_mm_h",0.)>.02:weather_name=ocean.surface_weather.rain_label(atlas.at(last_port,foot) if ashore else p)
	elif gust_front>.30:weather_name="SQUALL WINDS"
	elif ocean.bank_strength>.35:weather_name="SQUALL ON THE HORIZON"
	weather_name=ForgeVoyageWeather.seasonal_label(weather.observation,weather_name)
	# January 1, 1691 was Monday, matching the existing voyage bells' epoch.
	var date:=Time.get_datetime_dict_from_unix_time(floori((weather.world.utc(clock)-2440587.5)*86400.+longitude_seconds()))
	var months:=["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"]
	ui.status.text="%s   •   %s   •   %d %s   ·   %s"%[str(location).to_upper(),weather_name,date.day,months[date.month-1],clock_text(date.hour,date.minute)]
	var air:Dictionary=weather.sampled(p)
	var temperature:=""
	if air.has("temperature_c"):
		temperature="%d°%s"%[roundi(air.temperature_c if Weight.metric else air.temperature_c*1.8+32.),"C" if Weight.metric else "F"]
		ui.status.text+="   ·   "+temperature
	ui.instrument_status(location,weather_name,"%d %s, %d"%[date.day,months[date.month-1],date.year],clock_text(date.hour,date.minute),temperature)
	var tgt=atlas.ports[dest].p if route_points.size()<2 else route_points[mini(cursor,route_points.size()-1)]
	var diff:Vector2=tgt-p
	ui.objective.text=("Alongside  ·  "+str(atlas.ports[last_port].name)) if tied else ("%s   ·   steer %03d° to chart waypoint"%[atlas.ports[dest].name,posmod(roundi(rad_to_deg(atan2(diff.x,-diff.y))),360)] if not anchored else "At anchor")
	var base_values:Array
	if ashore:
		ui.objective.text="Ashore  ·  "+str(atlas.ports[last_port].name)
		base_values=["On foot","%03d°"%posmod(roundi(rad_to_deg(from)),360),"%d kn"%roundi(wind_speed*1.94384)]
	else:
		base_values=["%03d°"%posmod(roundi(rad_to_deg(heading)),360),"%.1f kn"%(speed*1.94384),"%03d° / %d kn"%[posmod(roundi(rad_to_deg(from)),360),roundi(wind_speed*1.94384)],"%d%%"%roundi(sail*100),"%d%%"%roundi(trim*100)]
	ui.set_navigation(base_values,ashore,Engine.get_frames_per_second() if fps else -1)
	inventory.update_hotbar(econ)
	ui.vitals.update_values(econ.health,econ.hunger,econ.thirst)
	ui.needs.text=angling.hint() if angling.mode or not angling.carried().is_empty() else ""
	if is_instance_valid(frost) and frost.exposure>.1:ui.needs.text+="  Cold exposure · %d%%"%roundi(frost.exposure*100.)
	ui.needs.visible=ui.needs.text!=""
	if below:
		ui.prompt.text="Cargo hold   ·   WASD walk   ·   J manifest   ·   Walk up the cargo steps"
		if vessel.ocean_rig:
			var caption=interior.observed(interior.to_local(eye.global_position),((interior.global_basis.inverse())*(-eye.global_basis.z)).normalized())
			if caption!="":ui.prompt.text=caption+"   ·   J manifest   ·   Walk up the cargo steps"
	elif ashore:
		var msg="WASD walk  ·  J manifest  ·  Warehouse beside the quay"
		if tied and foot.distance_to(passage.pier_end)<3.:msg="Walk the gangplank to board   ·   G pick up / set down"
		elif atlas.at_receiving(last_port,foot):
			msg="Receiving A   ·   G handle one package   ·   J manifest"
			var seen_id=ocean.harbors[last_port].observed_package(eye.global_position,-eye.global_basis.z) if ocean.harbors.has(last_port) else -1
			var selected=econ.job(seen_id if seen_id>=0 else econ.chosen)
			if selected!=null and selected.origin==last_port and selected.staged>0:
				ui.objective.text="%s   →   %s   ·   %d staged"%[str(selected.good).capitalize(),"Private trade" if selected.private else str(atlas.ports[selected.dest].name),selected.staged]
		elif foot.distance_to(atlas.service_at(last_port,"office"))<5.:msg="F talk to shipping clerk"
		elif foot.distance_to(atlas.service_at(last_port,"shop"))<5.:msg="F trade with town merchant"
		elif foot.distance_to(atlas.service_at(last_port,"yard"))<5.:msg="F visit shipyard"
		var load_data=econ.job(econ.carrying())
		if load_data!=null:msg=str(load_data.good).capitalize()+" × "+str(load_data.hand)+"   •   "+msg
		ui.prompt.text=msg
	elif tied:ui.prompt.text="E walk on deck   ·   F cast off   ·   M chart   ·   J manifest"
	elif helm:ui.prompt.text=("F make fast   ·   " if p.distance_to(atlas.ports[closest].p)<21 else "")+"A/D steer   ·   W/S sail   ·   Q/R sheet   ·   M chart   ·   E walk   ·   X anchor"
	else:ui.prompt.text="W/S hoist or reef   ·   F secure halyard" if station=="halyard" else "Q/R trim   ·   F secure sheet" if station=="sheet" else "WASD walk   ·   F take a line   ·   E at stern to steer"
	if sea_work.hook.equipped:ui.needs.text=sea_work.hook.hint()
	elif econ.gear.hook and not angling.equipped and sea_work.free_deck():ui.needs.text+="  ·  [K] Rope hook"
	var context:String=sea_work.prompt()
	if galley.target():context="Charcoal grill · F cook"
	if not stow.salvage_target().is_empty(): context="Recovered cask · F open · G handle"
	if station=="lookout":
		ui.prompt.text="Mast lookout · Look around · S climb down" if lookout.progress>=1. else "Ratlines · W climb up · S climb down"
		return
	if lookout.nearby()>=0:context="Ratlines · F take hold · W climb"
	if passage.route!=passage.FREE:
		ui.prompt.text="Walk across the gangplank" if passage.route==passage.GANGWAY else "Cargo steps · WASD walk"
		return
	var lantern_prompt:String=mount_lamps.prompt()
	if lantern_prompt!="":context=lantern_prompt
	if context!="":ui.prompt.text=context
	elif econ.carry_id!="":
		var box:Dictionary=econ.packages[econ.carry_id]
		ui.prompt.text="%s · %s · G release · Wheel reach · Q/R turn · Shift pitch · Ctrl roll%s"%[econ.freight_label(box),("1 "+str(box.kind).to_lower()+" · " if not box.has("equipment") else "")+Weight.pounds(box.lb)," · T turn on side" if box.kind=="Barrel" else ""]
		if ashore and tied and foot.distance_to(passage.pier_end)<2.:ui.prompt.text+=" · Walk aboard"
		elif ashore and atlas.at_receiving(last_port,foot):ui.prompt.text=econ.freight_label(box)+" · G hand over package"
		elif passage.near_hatch():ui.prompt.text+=" · V close hatch" if passage.hatch_open else " · V open hatch"
	elif not helm:
		var nearby:Dictionary=stow.pick_target()
		if not nearby.is_empty():
			var lot=econ.job(nearby.lot)
			if nearby.has("equipment"):
				ui.prompt.text=stow.Supplies.supply_name(nearby)+(" · F open" if nearby.equipment=="chest" else " · F drink" if nearby.equipment=="cask" else " · F return to bag")+" · G carry"
				return
			ui.prompt.text="%s · 1 %s · %s · G pick up"%[econ.freight_label(nearby),nearby.kind,Weight.pounds(nearby.lb)]
		elif passage.near_hatch():ui.prompt.text=("Cargo hatch open · Walk the steps · V or click door to close" if passage.hatch_open else "Cargo hatch · V or click door to open")
		elif tied and not below and not ashore:ui.prompt.text="Walk the gangplank to go ashore  ·  E at the tiller to steer"
	if (helm or context=="") and panama.notice()!="":ui.prompt.text=panama.notice()
	elif helm:
		var lock_prompt:String=inland.notice()
		if lock_prompt!="":ui.prompt.text=lock_prompt
func _exit_tree():
	for uniform_name in ["voyage_rain_grid","voyage_roof_map"]:
		RenderingServer.global_shader_parameter_set(uniform_name,null)
func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and angling:angling.reset_input()
	if what==NOTIFICATION_WM_CLOSE_REQUEST and active:write_save()

func region_for(town:Dictionary)->String:
	var x:=float(town.lon)
	var y:=float(town.lat)
	if x< -130 and y<30 or x>145 and y<23 or x>110 and y< -10:return "Pacific & Oceania"
	if x< -30:return "Americas & western Atlantic"
	if x<42 and y>=36:return "Europe & Mediterranean"
	if x<=50 and y<36:return "Africa & eastern Atlantic"
	return "Asia & Indian Ocean"
func survey_log(id:int):
	ui.chart.discovered=econ.seen
	ui.chart.cached_key.clear()
	if not discovery_note:return
	var region:=region_for(atlas.ports[id])
	var total:=0;var seen:=0
	for i in atlas.ports.size():
		if region_for(atlas.ports[i])==region:
			total+=1
			if econ.seen.has(i):seen+=1
	discovery_note.text="Gold · visited    Grey · unvisited    |    %s   %d / %d    ·    Worldwide   %d / %d"%[region,seen,total,econ.seen.size(),atlas.ports.size()]
func clock_text(hour:int,minute:int)->String:
	if preferences.value("Clock format","12-hour")=="24-hour":return "%02d:%02d"%[hour,minute]
	return "%d:%02d %s"%[(hour+11)%12+1,minute,"PM" if hour>=12 else "AM"]
func wheel_sheet(e:InputEvent)->bool:
	if not (e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]):return false
	if not active or page!="" or ashore or below or not (helm or station=="sheet") or econ.carry_id!="" or angling.equipped or mount_lamps.selected>=0 or sea_work.hook.equipped or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):return false
	trim=clampf(trim+(-1. if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.)*(.01 if e.shift_pressed else .05)*e.factor,0.,1.)
	return true
