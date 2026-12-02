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
	elif type=="shop":
		control(list,"Drinking water    ·    2 drinks    ·    1 silver","water",0)
		control(list,"Ship’s biscuit    ·    1 ration    ·    2 silver","food",0);merchandise(port,e,a)
	elif type=="yard":
		if e.commission.is_empty():line("Trade-in value    %d silver"%floori(float(e.Fleet.PRICES[e.hull])*.6))
		if port in [0,1,2,6,11,12,13,14,15] and e.tier()==3:control(list,"Return naval escort and recover your ship" if e.hull==6 else "Accept naval escort assignment    ·    64 slots","service",0)
		if e.hull==6:return
		if e.hull==0 and not e.coastal:control(list,"Coastal sloop refit    ·    Jamaican coast    ·    60 silver","refit",0)
		if e.hull==2 and not e.ocean_fit:control(list,"Ocean ketch refit    ·    Atlantic freight    ·    300 silver","refit",0)
		for i in 6:
			if i!=e.hull:control(list,"%s    ·    %d slots    ·    %d silver before trade-in"%[e.Fleet.NAMES[i],e.Fleet.SLOTS[i],e.Fleet.PRICES[i]],"hull",i)
	elif type=="manifest":
		if e.lots.is_empty():line("Your hold is clear. Visit the shipping office for freight.")
		for l in e.lots:
			var dest="Your merchandise" if l.private else str(a.ports[l.dest].name)
			control(list,"%s%s → %s    ·    %d staged / %d aboard / %d carried"%["✓  " if e.chosen==l.id else "",str(l.good).capitalize(),dest,l.staged,l.aboard,l.hand],"choose",l.id)
func merchandise(port,e,a):
	for g in e.stocks[port]:
		if e.stocks[port][g]<=0:continue
		control(list,"%s    ·    %d in stock    ·    %d silver / %s"%[str(g).capitalize(),e.stocks[port][g],e.price(port,g,true),str(a.goods[g][0]).to_lower()],"buy",g,e.occupied()<e.Fleet.SLOTS[e.hull] and e.money>=e.price(port,g,true))
