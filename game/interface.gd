extends CanvasLayer

signal command(action:String)
const Style=preload("res://ui/maritime.gd")
const INK=Style.IVORY
const SOFT=Style.MUTED
const GOLD=Style.BRASS
const PANEL=Style.NAVY
var root:=Control.new()
var menu:=PanelContainer.new()
var hud:=Control.new()
var map_panel:=PanelContainer.new()
var chart:=preload("res://chart.gd").new()
var navigation:Array=[]
var vitals=preload("res://ui/vitals.gd").new()
var objective:Label
var prompt:Label
var toast:Label
var status:Label
var title:Label
var subtitle:Label
var port_names=PackedStringArray()
var options:=VBoxContainer.new()
var title_font:=preload("res://assets/title.ttf")
var needs:Label
var notice_time:=0.0

const C=Style.C
func panel_style(c:Color)->StyleBox:
	return Style.panel(c.a)

func label(parent:Control,txt:String,pt:int,col:=INK)->Label:
	var l:=Label.new();l.text=txt;l.add_theme_font_size_override("font_size",pt);l.add_theme_color_override("font_color",col);parent.add_child(l)
	if pt>=18:l.add_theme_font_override("font",C.display())
	return l

func box(parent:Control,anchor:Vector2,offset:Vector2,min_size:=Vector2.ZERO)->PanelContainer:
	var p:=PanelContainer.new();parent.add_child(p);p.anchor_left=anchor.x;p.anchor_right=anchor.x;p.anchor_top=anchor.y;p.anchor_bottom=anchor.y;p.position=offset+parent.size*anchor;p.custom_minimum_size=min_size;p.add_theme_stylebox_override("panel",panel_style(PANEL));return p

func button(parent:Control,txt:String,action:String)->Button:
	var b:=Button.new();b.text=txt;b.alignment=HORIZONTAL_ALIGNMENT_LEFT;b.custom_minimum_size=Vector2(0,36)
	b.add_theme_font_size_override("font_size",16)
	var glyphs={"resume":"wheel","save":"save","load_list":"book","continue":"wheel","charter":"ship","inspect":"anchor","inventory":"chest","manifest":"book","chart":"chart","statistics":"stats","reputation":"flag","fishing_guide":"fish","settings":"settings","quit":"power","title":"back","back":"back","environment":"chart","fish_keys":"settings"}
	if glyphs.has(action):Style.mark(b,glyphs[action])
	parent.add_child(b)
	if action!="":b.pressed.connect(func():command.emit(action))
	return b

var shade:ColorRect
var summary:=PanelContainer.new()
var summary_lines:Array=[]
var gauges:Array=[]
var ship_location:Label
var wallet:HBoxContainer
var menu_column:=VBoxContainer.new()
var masthead:TextureRect
func setup_summary():
	root.add_child(summary)
	summary.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	summary.grow_vertical=Control.GROW_DIRECTION_BOTH
	summary.offset_left=-362;summary.offset_right=-14
	summary.offset_top=-235;summary.offset_bottom=225
	summary.add_theme_stylebox_override("panel",C.frame("panel",20,12))
	var col:=VBoxContainer.new();summary.add_child(col);col.add_theme_constant_override("separation",5)
	ship_location=label(col,"",13,GOLD);ship_location.hide()
	label(col,"Voyage Summary",24,GOLD);C.rule(col)
	for i in 7:
		var pair:=HBoxContainer.new();col.add_child(pair);pair.custom_minimum_size.y=32
		C.art(pair,C.sprite(["date","clock","ship","coins","crate","book","pin"][i]),29,26)
		var tag:=label(pair,["Date","Time","Ship","Silver","Cargo","Destination","Distance"][i],16)
		tag.custom_minimum_size.x=93;tag.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var value:=label(pair,"",17);value.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		value.size_flags_horizontal=Control.SIZE_EXPAND_FILL;value.clip_text=true
		value.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;summary_lines.append(value)
		if i==3:pair.hide()
		elif i<6:col.add_child(HSeparator.new())
	C.rule(col);label(col,"Quick Status",23,GOLD);C.rule(col)
	for i in 3:
		var row:=HBoxContainer.new();col.add_child(row)
		C.art(row,C.sprite(["heart","hunger","thirst"][i]),29,29)
		var stack:=VBoxContainer.new();row.add_child(stack);stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		stack.add_theme_constant_override("separation",0);label(stack,vitals.NAMES[i],16)
		var bar:=Bridge.meter(stack,[Color("#89cf48"),Color("#ffbf44"),Color("#23b9ec")][i],13)
		var number:=label(row,"",16);number.custom_minimum_size.x=46;number.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		number.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;gauges.append([bar,number])
	summary.hide()

func voyage_summary():
	var g=get_parent();var e=g.econ
	var date:=Time.get_datetime_dict_from_unix_time(floori((g.weather.world.utc(g.clock)-2440587.5)*86400.+g.longitude_seconds()))
	ship_location.text=("ASHORE" if g.ashore else "ALONGSIDE" if g.tied else "AT ANCHOR" if g.anchored else "UNDER WAY")+"    /    "+(str(g.atlas.ports[g.last_port].name).to_upper() if g.tied or g.ashore else "%03d°"%posmod(roundi(rad_to_deg(g.heading)),360))
	var values=["%d %s %d"%[date.day,["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"][date.month-1],date.year],g.clock_text(date.hour,date.minute),e.Fleet.NAMES[e.hull],preload("res://provisions.gd").silver(roundi(e.money*2.)),"%d  ·  %s"%[e.aboard(),preload("res://ui/weight.gd").pounds(e.loaded_freight_lb())],g.atlas.ports[g.dest].name,"%.2f NM"%g.remaining_nm if g.remaining_nm>=0 else "Unsurveyed"]
	for i in values.size():
		summary_lines[i].text=str(values[i]);summary_lines[i].tooltip_text=str(values[i])
	for i in 3:
		var value:int=roundi([e.health,e.hunger,e.thirst][i])
		gauges[i][0].value=value;gauges[i][1].text="%d%%"%value
	summary.show()

const Bridge=preload("res://ui/bridge.gd")
var weather_symbol:TextureRect
var status_fields:=[]
var helm_caps:HBoxContainer
var helm_labels:=[]
var tip_keys:HBoxContainer
var shortcuts:=[]
var tip_frame:PanelContainer
var extra:PanelContainer
var short_gear:HBoxContainer
var gear_text:Label
var catch_card:PanelContainer
var catch_help:Label
var route_icon:TextureRect
var lower:VBoxContainer

func build_instruments():
	var top:=VBoxContainer.new();hud.add_child(top);top.position=Vector2(10,9)
	top.add_theme_constant_override("separation",-2)
	var info:=Bridge.rail(top,12.,6.);info.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",15);info.add_child(row)
	for icon in ["pin","cloud","date","clock","temp"]:
		var group:=HBoxContainer.new();group.add_theme_constant_override("separation",5);row.add_child(group)
		var symbol:=Bridge.icon(group,icon,22. if icon=="cloud" else 19.)
		if icon=="cloud":weather_symbol=symbol
		var field:=Bridge.text(group,"",16);status_fields.append(field)
	# Keep the single-line accessible reading for the existing diagnostic tools.
	status=label(hud,"",12);status.hide()
	var where:=Bridge.rail(top,13.,4.);where.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	var location:=HBoxContainer.new();where.add_child(location);location.add_theme_constant_override("separation",8)
	route_icon=Bridge.icon(location,"anchor",21.)
	objective=Bridge.text(location,"",16)
	vitals.setup(self)
	lower=VBoxContainer.new();hud.add_child(lower)
	lower.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	lower.position+=Vector2(11,-14)
	lower.grow_vertical=Control.GROW_DIRECTION_BEGIN;lower.alignment=BoxContainer.ALIGNMENT_END
	lower.add_theme_constant_override("separation",2)
	lower.custom_minimum_size.x=438.
	var card:=Bridge.rail(lower,10.,7.)
	var strip:=HBoxContainer.new();strip.add_theme_constant_override("separation",3);card.add_child(strip)
	for i in 6:
		var instrument:=HBoxContainer.new();instrument.add_theme_constant_override("separation",4)
		instrument.size_flags_horizontal=Control.SIZE_EXPAND_FILL;strip.add_child(instrument)
		if i>0:
			instrument.draw.connect(func():
				var mid:=instrument.size.y*.5
				instrument.draw_line(Vector2(-3,mid-13),Vector2(-3,mid+13),Color("#d2ac6773"),.85,true))
		var icon:=Bridge.icon(instrument,["heading","speed","wind","sail","sheet","clock"][i],21.)
		var cell:=VBoxContainer.new();cell.add_theme_constant_override("separation",-1);instrument.add_child(cell)
		cell.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var legend:=Bridge.text(cell,"",13,Bridge.Gold)
		var number:=Bridge.text(cell,"",15)
		navigation.append([instrument,legend,number,icon])
	tip_frame=Bridge.rail(lower,10.,6.)
	prompt=Bridge.text(tip_frame,"",13);prompt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	tip_keys=HBoxContainer.new();tip_frame.add_child(tip_keys);tip_keys.add_theme_constant_override("separation",2)
	for title_text in ["Walk on Deck","Cast Off","Chart","Manifest"]:
		var cap:=Bridge.text(tip_keys,"",12,Bridge.Gold)
		cap.add_theme_stylebox_override("normal",Style.box(Color("#020916"),Color("#d6ac6a"),1,3,1))
		cap.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;cap.custom_minimum_size.x=18.;shortcuts.append(cap)
		var action:=Bridge.text(tip_keys,title_text,12);action.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tip_keys.hide()
	helm_caps=HBoxContainer.new();tip_frame.add_child(helm_caps);helm_caps.add_theme_constant_override("separation",3)
	for name_key in ["Steer","Sail","Sheet","Chart","Walk","Anchor"]:
		var key:=Bridge.text(helm_caps,"",11,Bridge.Gold)
		key.add_theme_stylebox_override("normal",Style.box(Color("#020916"),Color("#d6ac6a"),1,3,1))
		key.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;key.custom_minimum_size.x=16.;helm_labels.append(key)
		var operation:=Bridge.text(helm_caps,name_key,12);operation.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	helm_caps.hide()
	short_gear=HBoxContainer.new();tip_keys.add_child(short_gear)
	short_gear.add_theme_constant_override("separation",3)
	Bridge.icon(short_gear,"hook",17.)
	gear_text=Bridge.text(short_gear,"",12)
	extra=Bridge.rail(lower,12.,5.)
	needs=Bridge.text(extra,"",13);needs.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	extra.hide()
	catch_card=Bridge.rail(hud,22.,9.);catch_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	catch_card.grow_horizontal=Control.GROW_DIRECTION_BOTH;catch_card.grow_vertical=Control.GROW_DIRECTION_BOTH
	catch_card.anchor_bottom=.39;catch_card.anchor_top=.39
	var callout:=VBoxContainer.new();catch_card.add_child(callout)
	var title_row:=HBoxContainer.new();title_row.alignment=BoxContainer.ALIGNMENT_CENTER;callout.add_child(title_row)
	title_row.add_theme_constant_override("separation",11)
	Bridge.icon(title_row,"catch",42.);Bridge.text(title_row,"Fish on!",24,Bridge.Gold)
	catch_help=Bridge.text(callout,"",14);catch_help.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;catch_card.hide()

func instrument_status(place:String,weather:String,day:String,time:String,temperature:String):
	var fields:=[place,weather.capitalize(),day,time,temperature]
	for i in fields.size():
		if status_fields[i].text!=fields[i]:status_fields[i].text=fields[i]
	status_fields[4].get_parent().visible=temperature!=""
	var sky:=weather.to_lower()
	var icon:="rain" if "rain" in sky or "squall" in sky or "storm" in sky else ("cloud" if "cloud" in sky or "fog" in sky else "wind")
	weather_symbol.texture=Bridge.symbol(icon)

func finish_hud(g):
	route_icon.texture=Bridge.symbol("anchor" if g.tied or g.anchored else "heading")
	var docked:bool=prompt.text==g.preferences.hint_keys("E walk on deck   ·   F cast off   ·   M chart   ·   J manifest")
	if docked:
		var codes:=["E","F","M","J"]
		for i in codes.size():
			shortcuts[i].text=g.preferences.hint_keys(codes[i])
			if shortcuts[i].text.length()>2:docked=false
	var steering:bool=not docked and prompt.text==g.preferences.hint_keys("A/D steer   ·   W/S sail   ·   Q/R sheet   ·   M chart   ·   E walk   ·   X anchor")
	if steering:
		var bindings:=["A/D","W/S","Q/R","M","E","X"]
		for i in bindings.size():helm_labels[i].text=g.preferences.hint_keys(bindings[i])
		steering=helm_caps.get_combined_minimum_size().x<=417.
	helm_caps.visible=steering
	tip_keys.visible=docked;prompt.visible=not docked and not steering
	needs.text=needs.text.strip_edges().trim_prefix("·").strip_edges()
	gear_text.text=needs.text.replace("  ·  "," – ") if docked else ""
	var inline_gear:=docked and not needs.text.is_empty() and gear_text.get_combined_minimum_size().x<145.
	short_gear.visible=inline_gear
	if inline_gear and tip_keys.get_combined_minimum_size().x>417.:
		short_gear.hide();inline_gear=false
	needs.visible=not needs.text.is_empty() and not inline_gear
	extra.visible=needs.visible

func setup():
	root.theme=Style.build()
	add_child(root);root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(hud);hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	build_instruments()
	toast=label(hud,"",17);toast.anchor_left=.5;toast.anchor_right=.5;toast.anchor_top=.7;toast.anchor_bottom=.7;toast.offset_left=-400;toast.offset_right=400;toast.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_constant_override("outline_size",5);toast.add_theme_color_override("font_outline_color",Color("#152122"))
	shade=Style.vignette(root);setup_summary()
	root.add_child(menu);menu.anchor_top=.5;menu.anchor_bottom=.5
	menu.offset_left=43;menu.offset_right=405;menu.grow_vertical=Control.GROW_DIRECTION_BOTH
	menu.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	menu_column.add_theme_constant_override("separation",6);menu.add_child(menu_column)
	masthead=C.art(menu_column,C.sprite("brand"),348,110)
	C.rule(menu_column)
	title=label(menu_column,"Port Royal",32);title.add_theme_font_override("font",title_font)
	subtitle=label(menu_column,"",16);subtitle.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;subtitle.add_theme_stylebox_override("normal",C.frame("rail",13,7))
	menu_column.add_child(options);options.add_theme_constant_override("separation",1)
	wallet=C.stamp(root,get_parent())
	var pill:Control=wallet.get_parent()
	pill.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pill.grow_horizontal=Control.GROW_DIRECTION_BEGIN;pill.offset_right=-15;pill.offset_left=-337;pill.offset_top=18;pill.hide()
	root.add_child(map_panel);map_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new());C.backdrop(map_panel,"deck",Color("#bec0cc"))
	map_panel.add_child(chart);map_panel.hide()

func show_menu(kind:String,can_resume:bool,heavy:bool,squall:bool,roll:bool,low:bool,muted:bool):
	menu.show();shade.show();summary.hide();hud.hide();map_panel.hide()
	var paused:=kind=="pause"
	wallet.get_parent().visible=paused
	title.visible=kind not in ["start","pause"];subtitle.visible=not paused
	menu.offset_left=43;menu.offset_right=428 if paused else 410 if kind!="inspect" else 505
	menu.offset_top=-347 if paused else -295;menu.offset_bottom=300 if paused else 295
	menu_column.alignment=BoxContainer.ALIGNMENT_CENTER
	masthead.custom_minimum_size.y=77 if kind=="inspect" else 110
	if paused:voyage_summary()
	for b in options.get_children():options.remove_child(b);b.queue_free()
	var first:Button
	if kind=="start":
		var version := str(ProjectSettings.get_setting("application/config/version"))
		var build_label := version.replace("-playtest.", " Playtest ").replace("-forge.", " · Forge ")
		title.text = "Port Royal Atlantic"
		subtitle.text = "A worldwide sailing life     •     %s\nChoose your first wharf from the world chart." % build_label
		if can_resume:
			first=button(options,"Continue","continue")
			button(options,"Load Game","load_list")
		var start:=button(options,"New Game","charter")
		if first==null:first=start
		button(options,"Explore a port","inspect");button(options,"Controls & settings","settings");button(options,"Quit to desktop","quit")
	elif kind=="credits":
		title.text="Credits"
		subtitle.text="Music by Scott Buckley\nwww.scottbuckley.com.au\nCreative Commons Attribution 4.0\n\nTextures, HDR skies and scans by Poly Haven.\n\nSee MUSIC_CREDITS.txt and CREDITS.txt in the game folder for full credits and licenses."
		first=button(options,"Back","back")
	elif kind=="load_list":
		title.text="Load Game"
		subtitle.text="Choose a career, manual save or autosave."
		var saved:=OptionButton.new()
		saved.name="SavedVoyages"
		saved.fit_to_longest_item=false
		saved.clip_text=true
		options.add_child(saved)
		first=button(options,"Load selected voyage","load_selected")
		button(options,"Back","back")
	elif kind=="inspect":
		title.text="Explore a port";subtitle.text="Choose a waterfront to visit. Your career voyage is saved separately."
		var select=OptionButton.new();options.add_child(select)
		for port_name in port_names:select.add_item(port_name)
		first=Button.new();first.text="Step ashore";options.add_child(first);first.pressed.connect(func():command.emit("visit/"+str(select.selected)))
		var dusk=button(options,"Visit selected port after dark","")
		dusk.pressed.connect(func():command.emit("dusk/"+str(select.selected)))
		button(options,"Lights, bells & wildlife","environment")
		var visits=HBoxContainer.new();options.add_child(visits)
		button(visits,"Port Royal in rain","rain_visit");button(visits,"Port Royal after dark","night_visit")
		var ships=OptionButton.new();options.add_child(ships)
		var trials=[["Boston • New England shallop","shallop_trial"],["Charles Town • Trading ketch","ketch_trial"],["New York • Atlantic merchantman","merchant_trial"],["Willemstad • Dutch fluyt","ocean_trial/4"],["Havana • Spanish fleet galleon","ocean_trial/5"],["Port Royal • English naval escort","ocean_trial/6"]]
		for trial in trials:ships.add_item(trial[0])
		ships.select(3)
		var embark=Button.new();embark.text="Sail selected ship";options.add_child(embark)
		embark.pressed.connect(func():command.emit(trials[ships.selected][1]))
		button(options,"Back","back")
	elif kind=="environment":
		title.text="Atlantic environment";subtitle.text="Free exploration. These visits have their own starting time and leave your career save untouched."
		first=button(options,"Boston harbor entrance at night","beacon")
		button(options,"Boston • Old North bells","church/15")
		button(options,"New York • Trinity bells","church/14")
		button(options,"Philadelphia • Christ Church bells","church/13")
		button(options,"Offshore wildlife from the helm","offshore")
		button(options,"Back to port visits","inspect")
	elif kind=="charter":
		title.text="The first voyage";subtitle.text="Choose your home port. You begin with a coastal sloop and 40 silver. Each career has its own saves."
		var start_port=OptionButton.new();options.add_child(start_port)
		for name_text in port_names:start_port.add_item(name_text)
		first=Button.new();options.add_child(first);first.text="Board the coastal sloop";first.pressed.connect(func():command.emit("begin/"+str(start_port.selected)));button(options,"Back","back")

	else:
		title.text="Ship’s journal";subtitle.text="Voyage paused"
		first=button(options,"Resume Voyage","resume")
		if not heavy:button(options,"Save Game","save")
		if can_resume:
			var load_game:=button(options,"Load Game","load_list");load_game.icon=C.sprite("folder")
		button(options,"Settings","settings")
		var controls:=button(options,"Controls","")
		controls.icon=C.sprite("controls")
		controls.pressed.connect(func():get_parent().menu("settings");get_parent().preferences.show_section("Controls"))
		var credits:=button(options,"Credits","");credits.icon=C.sprite("book")
		credits.pressed.connect(func():get_parent().menu("credits"))
		button(options,"Exit to Main Menu","title")
		button(options,"Exit to Desktop","quit").icon=C.sprite("power")
		var dock:=C.card(options,0,"panel",9,6);dock.add_theme_constant_override("separation",2)
		var links:=GridContainer.new();links.columns=3;dock.add_child(links)
		links.add_theme_constant_override("h_separation",3);links.add_theme_constant_override("v_separation",3)
		var tackle_link:=button(dock,"Fishing Equipment","tackle");tackle_link.icon=C.sprite("fish");tackle_link.custom_minimum_size.y=29;tackle_link.add_theme_stylebox_override("normal",C.frame("rail",7,3))
		for pair in [["Inventory","inventory"],["Manifest","manifest"],["Fishing Guide","fishing_guide"],["Chart","chart"],["Reputation","reputation"],["Statistics","statistics"]]:
			var link:=button(links,pair[0],pair[1]);link.add_theme_font_size_override("font_size",15)
			link.add_theme_stylebox_override("normal",C.frame("rail",6.,3.))
			link.add_theme_stylebox_override("hover",C.frame("selected",6.,3.))
			link.alignment=HORIZONTAL_ALIGNMENT_CENTER
			link.add_theme_constant_override("icon_max_width",20);link.add_theme_constant_override("h_separation",5)
			link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for btn in options.get_children():
		if btn is Button and not btn is OptionButton:
			btn.custom_minimum_size.y=50 if paused else 37 if kind=="inspect" else 48
			btn.add_theme_font_size_override("font_size",25 if paused else 21 if kind=="start" else 17)
			btn.add_theme_constant_override("icon_max_width",32 if paused else 27)
			btn.add_theme_constant_override("h_separation",20)
			for state in ["normal","focus","hover","pressed"]:
				btn.add_theme_stylebox_override(state,C.frame("rail" if state=="normal" else "selected",28.,4.))
	first.grab_focus()

func play():
	wallet.get_parent().hide();shade.hide();summary.hide();menu.hide();hud.show()

func message(txt:String):
	toast.text=txt;notice_time=4.0

func tick(dt:float):
	notice_time=maxf(0,notice_time-dt);toast.visible=notice_time>0 and not (catch_card.visible and toast.text.begins_with("Fish on!"))

func set_navigation(values:Array,ashore:bool,rate:int):
	var titles:=["Mode","Wind from","Wind"] if ashore else ["Heading","Speed","Wind","Sail","Sheet"]
	for i in navigation.size():
		var is_fps:=i==values.size() and rate>=0
		var item:Array=navigation[i]
		item[0].visible=i<values.size() or is_fps
		if i<values.size() or is_fps:
			item[1].text="FPS" if is_fps else titles[i]
			item[2].text=str(rate) if is_fps else values[i]
			item[3].visible=not is_fps
			if is_fps:continue
			item[3].texture=Bridge.symbol((["anchor","heading","wind"] if ashore else ["heading","speed","wind","sail","sheet"])[i])
			var edge:=float((24 if i==0 else 17) if rate>=0 else (35 if i==0 else 23))
			item[3].custom_minimum_size=Vector2.ONE*edge
