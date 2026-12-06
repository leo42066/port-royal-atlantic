extends CanvasLayer
signal action(cmd:String,value:Variant)
var frame:=PanelContainer.new()
var layout:=VBoxContainer.new()
var tabs:=HBoxContainer.new()
var list:=VBoxContainer.new()
var title:=Label.new()
var caption:=Label.new()
var balance:=Label.new()
var page=""
var place=""
var clerk_tab="Freight"
var portrait:=TextureRect.new()
var scroll:=ScrollContainer.new()
var ui
func setup(h):
	ui=h;add_child(frame);frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER);frame.offset_left=-424;frame.offset_right=424;frame.offset_top=-271;frame.offset_bottom=271
	frame.add_theme_stylebox_override("panel",ui.panel_style(Color("#10282af8")));frame.add_child(layout)
	layout.add_theme_constant_override("separation",9)
	var bar=HBoxContainer.new();layout.add_child(bar)
	title.add_theme_font_override("font",ui.title_font);title.add_theme_font_size_override("font_size",32);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;bar.add_child(title)
	balance.add_theme_color_override("font_color",ui.GOLD);bar.add_child(balance)
	caption.add_theme_color_override("font_color",ui.SOFT);layout.add_child(caption)
	layout.add_child(tabs);layout.add_child(HSeparator.new());var content=HBoxContainer.new();layout.add_child(content);content.size_flags_vertical=Control.SIZE_EXPAND_FILL;content.add_theme_constant_override("separation",16);content.add_child(portrait);portrait.custom_minimum_size=Vector2(140,0);portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;content.add_child(scroll);scroll.custom_minimum_size.y=292;scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.add_child(list);list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	control(layout,"Return to the wharf    [Esc]","close",0);frame.hide()
func clear(node):
	for c in node.get_children():node.remove_child(c);c.queue_free()
func control(parent,text:String,cmd:String,v:Variant,enabled=true):
	var b=Button.new();b.text=text;b.alignment=HORIZONTAL_ALIGNMENT_LEFT;b.disabled=not enabled;b.custom_minimum_size.y=34;b.add_theme_font_size_override("font_size",15)
	var style=ui.panel_style(Color("#284348"));style.content_margin_top=4;style.content_margin_bottom=4;b.add_theme_stylebox_override("normal",style)
	var over=style.duplicate();over.bg_color=Color("#42615c");b.add_theme_stylebox_override("hover",over)
	parent.add_child(b);b.pressed.connect(func():action.emit(cmd,v));return b
func line(t:String):ui.label(list,t,16,ui.SOFT)
func display(type:String,port:int,e,a):
	portrait.visible=type!="manifest"
	if portrait.visible:portrait.texture=load("res://characters/portraits/"+str({"clerk":"clerk","shop":"merchantwoman","yard":"chandler"}[type])+".jpg")
	page=type;frame.show();clear(tabs);clear(list)
	var name:String=a.ports[port].name
	title.text={"clerk":"Shipping Office","shop":"Town Merchant","yard":"Shipyard","manifest":"Cargo Manifest"}[type]
	balance.text="%d silver    •    %d / %d slots booked"%[e.money,e.occupied(),e.Fleet.SLOTS[e.hull]]
	caption.text=name+"    /    "+str(e.Fleet.NAMES[e.hull])
	if type=="clerk":
		e.make_board(port)
		for tag in ["Freight","Buy cargo","In demand here"]:control(tabs,tag,"tab",tag,tag!=clerk_tab)
		if clerk_tab=="Freight":
			for i in e.board.size():
				var o=e.board[i];control(list,"%s   →   %s     ·     %d slots     ·     %d silver"%[str(o.good).capitalize(),a.ports[o.dest].name,o.qty,o.fee],"sign",i,e.occupied()+o.qty<=e.Fleet.SLOTS[e.hull])
			if e.board.is_empty():line("All posted freight has been booked for this departure.")
		elif clerk_tab=="In demand here":
			for g in e.stocks[port]:
				if e.need(port,g)>0:line("%s    ·    %d wanted    ·    %d silver for the next package"%[str(g).capitalize(),e.need(port,g),e.price(port,g,false)])
		else:merchandise(port,e,a)
	elif type=="yard":
		yard(port,e,a)
	elif type=="manifest":
		if e.lots.is_empty():line("Your hold is clear. Visit the shipping office for freight.")
		for l in e.lots:
			var dest="Your merchandise" if l.private else str(a.ports[l.dest].name)
			control(list,"%s%s → %s    ·    %d staged / %d aboard / %d carried"%["✓  " if e.chosen==l.id else "",str(l.good).capitalize(),dest,l.staged,l.aboard,l.hand],"choose",l.id)
func merchandise(port,e,a):
	for g in e.stocks[port]:
		if e.stocks[port][g]<=0:continue
		control(list,"%s    ·    %d in stock    ·    %d silver / %s"%[str(g).capitalize(),e.stocks[port][g],e.price(port,g,true),str(a.goods[g][0]).to_lower()],"buy",g,e.occupied()<e.Fleet.SLOTS[e.hull] and e.money>=e.price(port,g,true))

var order_type:=""
var order_hull:=-1
var quoted_hull:=-1
var quoted_port:=-1
var quoted_net:=0
func clear_order():
	order_type=""
	order_hull=-1
func cost(e,cmd:String,id:int)->int:
	if cmd=="refit":return 300 if id==2 else 60
	if cmd=="hull":return int(e.Fleet.PRICES[id])-floori(float(e.Fleet.PRICES[e.hull])*.6)
	return 0
func order_valid(port:int,e,a)->bool:
	if order_hull<0 or order_hull>=7 or quoted_port!=port or quoted_hull!=e.hull or quoted_net!=cost(e,order_type,order_hull):return false
	match order_type:
		"refit":return order_hull==e.hull and (e.hull==0 and not e.coastal or e.hull==2 and not e.ocean_fit)
		"hull":return order_hull!=e.hull and order_hull in preload("res://world/yards.gd").stock(a.ports[port].name) and e.commission.is_empty()
		"service":return e.tier()==3 and (port in [0,1,2,6,11,12,13,14,15] or a.ports[port].name=="London") and order_hull==(int(e.commission.hull) if e.hull==6 else 6)
	return false
func quote(port:int,e,cmd:String,id:int):
	order_type=cmd;order_hull=id;quoted_hull=e.hull;quoted_port=port;quoted_net=cost(e,cmd,id)
func yard_note(t:String):
	var l=ui.label(list,t,15,ui.SOFT)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
func specs(e,id:int)->String:
	return "%s   ·   %.1f × %.1f m   ·   %d slots"%[e.Fleet.NAMES[id],e.Fleet.LENGTH[id],e.Fleet.BEAM[id],e.Fleet.SLOTS[id]]
func yard(port:int,e,a):
	var yards=preload("res://world/yards.gd")
	if not order_valid(port,e,a):
		clear_order()
		line("Alongside    /    "+specs(e,e.hull))
		if e.ocean_fit:yard_note("Ocean ketch refit installed. Eligible for escort service at participating yards.")
		if e.coastal:yard_note("Coastal sloop refit installed. Faster hoisting and reefing.")
		if (port in [0,1,2,6,11,12,13,14,15] or a.ports[port].name=="London") and e.tier()==3:
			control(list,"Inspect return to your merchant ship" if e.hull==6 else "Inspect escort assignment","quote",["service",int(e.commission.hull) if e.hull==6 else 6])
		if e.hull==6:return
		if e.hull==0 and not e.coastal:control(list,"Inspect coastal sloop refit    ·    60 silver","quote",["refit",0])
		if e.hull==2 and not e.ocean_fit:control(list,"Inspect ocean ketch refit    ·    300 silver","quote",["refit",2])
		if yards.stock(a.ports[port].name).is_empty():yard_note("This yard carries no replacement hulls.")
		for i in yards.stock(a.ports[port].name):
			if i!=e.hull:control(list,"Inspect %s    ·    %d silver before trade-in"%[e.Fleet.NAMES[i],e.Fleet.PRICES[i]],"quote",["hull",i])
		return
	var item_name:String=e.Fleet.NAMES[order_hull]
	if order_type=="refit":item_name="Ocean ketch refit" if order_hull==2 else "Coastal sloop refit"
	line(item_name+"    /    Inspect before signing")
	preview(order_hull,yards.made(a.ports[port].name,order_hull) if order_type=="hull" else (e.builder if order_type=="refit" and e.builder!="" else yards.CLASSIC[order_hull]))
	if order_type=="refit":
		line("Fitted to    /    "+specs(e,e.hull))
		if order_hull==2:
			yard_note("Unlocks escort assignments at participating yards, including Boston and Port Royal. Water aboard increases from %d to %d once. Worldwide freight is already available."%[e.water,e.water+8])
		else:yard_note("Hoist and reef the sail at 43%% per second, up from 33%%. Water aboard increases from %d to %d once."%[e.water,e.water+4])
		yard_note("Appearance, hull speed, hold, cargo and signed contracts stay the same.")
	else:
		line("Current    /    "+specs(e,e.hull))
		line("Proposed    /    "+specs(e,order_hull))
		if order_type=="hull":yard_note("Exchange your ship at the berth. Price %d silver with %d credited for your hull. Installed refits leave with that hull."%[e.Fleet.PRICES[order_hull],int(e.Fleet.PRICES[order_hull])-quoted_net])
		else:yard_note("Recover the ship held at the yard." if e.hull==6 else "Borrow the escort. The yard holds your vessel until you return it.")
	var reason:=""
	if e.money<quoted_net:reason="Insufficient silver."
	if order_type!="refit" and (e.carry_id!="" or e.transit_count()>0 or e.occupied()>e.Fleet.SLOTS[order_hull]):reason="Unload freight and check the new hold capacity first."
	if reason!="":line(reason)
	var buttons:=HBoxContainer.new();list.add_child(buttons)
	control(buttons,"Back to stock","cancel_order",0)
	control(buttons,"Confirm · "+("pay %d silver"%quoted_net if quoted_net>0 else ("receive %d silver"%-quoted_net if quoted_net<0 else "no charge")),"confirm_order",0,reason=="")
func preview(id:int,home:String):
	var card:=SubViewportContainer.new()
	card.custom_minimum_size=Vector2(400,150);card.stretch=true
	list.add_child(card)
	var vp:=SubViewport.new();vp.own_world_3d=true;vp.size=Vector2i(660,150)
	vp.msaa_3d=Viewport.MSAA_2X
	card.add_child(vp)
	var model=preload("res://fleet.gd").new()
	vp.add_child(model);model.build(id);model.animate(0.,.45,1.8,1.,0.)
	preload("res://world/yards.gd").fit_ensign(model,home)
	preload("res://world/yards.gd").fly(model,1.8,5.,0.)
	var h:float=[10.27,6.52,14.29,22.26,25.25,33.96,30.85][id]
	var cam:=Camera3D.new();vp.add_child(cam);cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=h*1.37
	var focus=Vector3.UP*h*.43
	cam.position=focus+Vector3(60,8,-32);cam.look_at(focus);cam.current=true
	var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#52777b")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#fff0db");env.ambient_light_energy=.9;cam.environment=env
	var sun:=DirectionalLight3D.new();vp.add_child(sun);sun.rotation_degrees=Vector3(-38,60,0)
	var spin:=HSlider.new();spin.max_value=360.;spin.accessibility_name="Rotate ship preview";spin.tooltip_text="Rotate ship";list.add_child(spin)
	spin.value_changed.connect(func(x):model.rotation.y=deg_to_rad(x);vp.render_target_update_mode=SubViewport.UPDATE_ONCE)
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE
