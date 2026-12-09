extends CanvasLayer

signal command(action:String)
const INK=Color("#f1ebda")
const SOFT=Color("#c7cec3")
const GOLD=Color("#e7c78a")
const PANEL=Color("#122527ef")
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

func panel_style(c:Color)->StyleBoxFlat:
	var s:=StyleBoxFlat.new();s.bg_color=c;s.set_corner_radius_all(3)
	s.content_margin_left=19;s.content_margin_right=19;s.content_margin_top=13;s.content_margin_bottom=13
	return s

func label(parent:Control,txt:String,pt:int,col:=INK)->Label:
	var l:=Label.new();l.text=txt;l.add_theme_font_size_override("font_size",pt);l.add_theme_color_override("font_color",col);parent.add_child(l);return l

func box(parent:Control,anchor:Vector2,offset:Vector2,min_size:=Vector2.ZERO)->PanelContainer:
	var p:=PanelContainer.new();parent.add_child(p);p.anchor_left=anchor.x;p.anchor_right=anchor.x;p.anchor_top=anchor.y;p.anchor_bottom=anchor.y;p.position=offset+parent.size*anchor;p.custom_minimum_size=min_size;p.add_theme_stylebox_override("panel",panel_style(PANEL));return p

func button(parent:Control,txt:String,action:String)->Button:
	var b:=Button.new();b.text=txt;b.alignment=HORIZONTAL_ALIGNMENT_LEFT;b.custom_minimum_size=Vector2(0,36)
	b.add_theme_font_size_override("font_size",16)
	b.add_theme_color_override("font_color",INK)
	for state in ["normal","hover","pressed","focus"]:
		var sty:=panel_style(Color("#294447") if state=="normal" else Color("#47635f"))
		sty.content_margin_top=5;sty.content_margin_bottom=5;b.add_theme_stylebox_override(state,sty)
	parent.add_child(b)
	if action!="":b.pressed.connect(func():command.emit(action))
	return b

func setup():
	add_child(root);root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(hud);hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var top:=box(hud,Vector2.ZERO,Vector2(22,20))
	var topcol:=VBoxContainer.new();top.add_child(topcol)
	status=label(topcol,"PORT ROYAL   /   1691",12,GOLD)
	objective=label(topcol,"",19)
	vitals.setup(self)
	# Keep the lower edge above the hotbar. Wrapped hints can grow up and shrink back.
	var dock:=VBoxContainer.new()
	hud.add_child(dock)
	dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	dock.position+=Vector2(22,-58)
	dock.grow_vertical=Control.GROW_DIRECTION_BEGIN
	dock.alignment=BoxContainer.ALIGNMENT_END
	var lower:=PanelContainer.new()
	dock.add_child(lower)
	lower.add_theme_stylebox_override("panel",panel_style(PANEL))
	var lowercol:=VBoxContainer.new();lower.add_child(lowercol)
	var strip:=HBoxContainer.new();strip.add_theme_constant_override("separation",17);lowercol.add_child(strip)
	for i in 6:
		var cell:=VBoxContainer.new();cell.add_theme_constant_override("separation",0);strip.add_child(cell)
		var legend:=label(cell,"",11,GOLD);var number:=label(cell,"",20);number.add_theme_font_override("font",title_font)
		navigation.append([cell,legend,number])
	# Measure headings, number formats and spacing once, before the HUD is shown.
	# Prompts wrap at this width so different cargo and readings cannot widen the panel.
	set_navigation(["888°","88.8 kn","888° / 888 kn","100%","100%"],false,888)
	strip.custom_minimum_size.x=strip.get_combined_minimum_size().x
	set_navigation([],false,-1)
	prompt=label(lowercol,"",13,SOFT);prompt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	needs=label(lowercol,"",12,SOFT);needs.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;needs.hide()
	toast=label(hud,"",17);toast.anchor_left=.5;toast.anchor_right=.5;toast.anchor_top=.7;toast.anchor_bottom=.7;toast.offset_left=-400;toast.offset_right=400;toast.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_constant_override("outline_size",5);toast.add_theme_color_override("font_outline_color",Color("#152122"))
	root.add_child(menu);menu.anchor_left=0;menu.anchor_top=.5;menu.anchor_right=0;menu.anchor_bottom=.5;menu.offset_left=48;menu.offset_right=477;menu.grow_vertical=Control.GROW_DIRECTION_BOTH;menu.add_theme_stylebox_override("panel",panel_style(PANEL))
	var col:=VBoxContainer.new();col.add_theme_constant_override("separation",9);menu.add_child(col)
	label(col,"ATLANTIC     /     MARITIME ALPHA",13,GOLD)
	title=label(col,"Port Royal",43);title.add_theme_font_override("font",title_font)
	subtitle=label(col,"",16,SOFT);subtitle.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	col.add_child(HSeparator.new());col.add_child(options)
	root.add_child(map_panel);map_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER);map_panel.offset_left=-490;map_panel.offset_top=-300;map_panel.offset_right=490;map_panel.offset_bottom=300;map_panel.add_theme_stylebox_override("panel",panel_style(PANEL));map_panel.add_child(chart);map_panel.hide()

func show_menu(kind:String,can_resume:bool,heavy:bool,squall:bool,roll:bool,low:bool,muted:bool):
	menu.show();hud.hide();map_panel.hide()
	for b in options.get_children():options.remove_child(b);b.queue_free()
	var first:Button
	if kind=="start":
		var version := str(ProjectSettings.get_setting("application/config/version"))
		var build_label := version.replace("-playtest.", " Playtest ").replace("-forge.", " · Forge ")
		title.text = "Port Royal"
		subtitle.text = "A worldwide sailing life     •     %s\nChoose your first wharf from the world chart." % build_label
		if can_resume:
			first=button(options,"Continue","continue")
			button(options,"Load Game","load_list")
		var start:=button(options,"New Game","charter")
		if first==null:first=start
		button(options,"Explore a port","inspect");button(options,"Controls & settings","settings");button(options,"Quit to desktop","quit")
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
		first=button(options,"Return to the voyage","resume");
		if not heavy:button(options,"Save voyage","save")
		var reports:=HBoxContainer.new();options.add_child(reports)
		button(reports,"Reputation","reputation");button(reports,"Statistics","statistics")
		button(options,"Fishing Guide","fishing_guide")
		button(options,"Controls & settings","settings");button(options,"Return to title","title")
	first.grab_focus()

func play():
	menu.hide();hud.show()

func message(txt:String):
	toast.text=txt;notice_time=4.0

func tick(dt:float):
	notice_time=maxf(0,notice_time-dt);toast.visible=notice_time>0

func set_navigation(values:Array,ashore:bool,rate:int):
	var titles:=["Mode","Wind from","Wind"] if ashore else ["Heading","Speed","Wind from","Sail","Sheet"]
	for i in navigation.size():
		var is_fps:=i==values.size() and rate>=0
		navigation[i][0].visible=i<values.size() or is_fps
		if i<values.size() or is_fps:
			navigation[i][1].text="FPS" if is_fps else titles[i]
			navigation[i][2].text=str(rate) if is_fps else values[i]
