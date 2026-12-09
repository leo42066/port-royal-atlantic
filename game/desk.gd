extends CanvasLayer
signal action(cmd:String,value:Variant)
var frame:=PanelContainer.new()
var layout:=VBoxContainer.new()
const C=preload("res://ui/cinematic.gd")
var tabs:=VBoxContainer.new()
var stage:VBoxContainer
var rail:VBoxContainer
var records:VBoxContainer
var header:HBoxContainer
var headline:Label
var body:=HBoxContainer.new()
var shell:=VBoxContainer.new()
var bottom:=HBoxContainer.new()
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
	ui=h;frame.theme=ui.Style.build();scroll.follow_focus=true;scroll.focus_mode=Control.FOCUS_ALL
	add_child(frame);C.screen(frame)
	frame.add_child(shell);shell.add_theme_constant_override("separation",14)
	shell.add_child(layout);layout.size_flags_vertical=Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation",9);layout.add_child(body)
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",10)
	rail=C.card(body,228,"rail",12,14)
	headline=ui.label(rail,"",24,ui.GOLD);headline.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	C.rule(rail)
	rail.add_child(title);title.add_theme_font_size_override("font_size",19);title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	rail.add_child(tabs);tabs.add_theme_constant_override("separation",5);rail.add_spacer(false)
	rail.add_child(portrait);portrait.custom_minimum_size=Vector2(140,119)
	portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	balance.add_theme_color_override("font_color",ui.GOLD);rail.add_child(balance);balance.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	control(rail,"Close    [Esc]","close",0)
	records=C.card(body,0,"panel",12,12)
	records.add_child(scroll);scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(list);list.size_flags_horizontal=Control.SIZE_EXPAND_FILL;list.add_theme_constant_override("separation",6)
	stage=C.card(body,400,"panel",14,10)
	layout.add_child(bottom);bottom.add_theme_stylebox_override("panel",C.frame())
	caption.add_theme_color_override("font_color",ui.INK);caption.add_theme_stylebox_override("normal",C.frame("rail",15,7))
	caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL;bottom.add_child(caption)
	frame.hide()
func describe(parent:Control,text:String,pt:=16,color:=C.WHITE)->Label:
	var lab:Label=ui.label(parent,text,pt,color);lab.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return lab

func still(parent:Control,tex:Texture2D,height:float):
	var pic:=C.art(parent,tex,0,height)
	pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	return pic

func side_by_side(parent:Control,first:String,second:String):
	var pair:=HBoxContainer.new();parent.add_child(pair);pair.custom_minimum_size.y=23
	var key:=describe(pair,first,15,ui.SOFT);key.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var value:=describe(pair,second,16);value.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;value.size_flags_stretch_ratio=1.5

func clear(node):
	for c in node.get_children():node.remove_child(c);c.queue_free()
func control(parent,text:String,cmd:String,v:Variant,enabled=true):
	var b=Button.new();b.text=text;b.alignment=HORIZONTAL_ALIGNMENT_LEFT;b.disabled=not enabled;b.custom_minimum_size.y=34;b.add_theme_font_size_override("font_size",15)
	if not enabled and cmd in ["tab","market_tab","catalog_hull"]:ui.Style.current(b)
	if cmd=="tab":
		ui.Style.mark(b,{"Freight":"book","Buy cargo":"crate","In demand here":"coins"}[v])
		b.add_theme_font_size_override("font_size",17)
	var icons={"log":"book","awards":"flag","recovery":"anchor","catalog":"ship","manifest":"book"}
	if cmd=="book_page" and icons.has(v):ui.Style.mark(b,icons[v])
	if cmd=="close":ui.Style.mark(b,"back")
	if parent==list:
		b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.y=48
	if parent==tabs:b.custom_minimum_size.y=45;b.add_theme_font_size_override("font_size",16)
	if cmd in ["confirm_order","order_import","checkout","sign","collect_import"]:
		b.add_theme_stylebox_override("normal",C.frame("trade",14,8))
		b.alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size.y=44
	b.tooltip_text=text
	parent.add_child(b);b.pressed.connect(func():action.emit(cmd,v));return b
func line(t:String):describe(list,t,16,ui.SOFT)
func display(type:String,port:int,e,a):
	portrait.visible=type in ["clerk","shop","yard"]
	if portrait.visible:portrait.texture=load("res://characters/portraits/"+str({"clerk":"clerk","shop":"merchantwoman","yard":"chandler"}[type])+".jpg")
	if page!=type:scroll.scroll_vertical=0
	page=type;frame.show();clear(tabs);clear(list);clear(stage)
	if is_instance_valid(header):shell.remove_child(header);header.queue_free()
	header=C.header(shell,get_parent(),type if type in ["yard","catalog","clerk","shop"] else "manifest");shell.move_child(header,0)
	var yard_page:=type in ["yard","catalog"]
	stage.get_parent().visible=true
	stage.get_parent().custom_minimum_size.x=795 if type=="catalog" else 740 if yard_page else 492 if type=="manifest" else 456 if type=="shop" else 399
	stage.get_parent().add_theme_stylebox_override("panel",StyleBoxEmpty.new() if yard_page else C.frame("panel",14,10))
	headline.text={"manifest":"Cargo Manifest","clerk":"Freight Office","yard":"Shipyard","catalog":"Shipyard","shop":"Provisions"}.get(type,"Ship’s Journal")
	title.visible=type not in ["catalog","manifest"]
	rail.get_parent().custom_minimum_size.x=170 if type=="catalog" else 191 if type=="yard" else 207 if type in ["clerk","manifest"] else 228
	balance.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

	var name:String=a.ports[port].name
	title.text={"clerk":"Shipping Office","shop":"Town Merchant","yard":"Shipyard","manifest":"Cargo Manifest","log":"Captain’s logbook","awards":"Achievements","catalog":"Shipbuilder catalog","recovery":"Grounding recovery"}[type]
	if type in ["clerk","shop","yard"]:
		title.text=preload("res://world/waterfront.gd").business(name,{"clerk":"office","shop":"shop","yard":"yard"}[type])
	balance.text="%d silver    •    %d / %d slots booked"%[e.money,e.occupied(),e.Fleet.SLOTS[e.hull]]
	caption.text=name+"    /    "+str(e.Fleet.NAMES[e.hull])
	if type=="clerk":
		e.make_board(port)
		for tag in ["Freight","Buy cargo","In demand here"]:control(tabs,tag,"tab",tag,tag!=clerk_tab)
		if clerk_tab=="Freight":pass
		elif clerk_tab=="In demand here":
			for g in e.stocks[port]:
				if e.need(port,g)>0:line("%s    ·    %d wanted    ·    %d silver for the next package"%[str(g).capitalize(),e.need(port,g),e.price(port,g,false)])
		else:merchandise(port,e,a)
	elif type=="yard":
		yard(port,e,a)
		if not order_valid(port,e,a):preview(e.hull,e.builder if e.builder!="" else preload("res://world/yards.gd").CLASSIC[e.hull])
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
	if cmd=="refit":return 60
	if cmd=="hull":return int(e.Fleet.PRICES[id])-floori(float(e.Fleet.PRICES[e.hull])*.6)
	return 0
func order_valid(port:int,e,a)->bool:
	if order_hull<0 or order_hull>=7 or quoted_port!=port or quoted_hull!=e.hull or quoted_net!=cost(e,order_type,order_hull):return false
	match order_type:
		"refit":return order_hull==0 and e.hull==0 and not e.coastal
		"hull":return order_hull!=e.hull and order_hull in preload("res://world/yards.gd").stock(a.ports[port].name) and e.commission.is_empty()
		"return_ship":return e.hull==6 and not e.commission.is_empty() and order_hull==int(e.commission.hull)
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
		if e.coastal:yard_note("Coastal sloop refit installed. Faster hoisting and reefing.")
		if e.hull==6 and not e.commission.is_empty():
			control(list,"Recover your merchant ship","quote",["return_ship",int(e.commission.hull)])
		if e.hull==6:return
		if e.hull==0 and not e.coastal:control(list,"Inspect coastal sloop refit    ·    60 silver","quote",["refit",0])
		if yards.stock(a.ports[port].name).is_empty():yard_note("This yard carries no replacement hulls.")
		for i in yards.stock(a.ports[port].name):
			if i!=e.hull:control(list,"Inspect %s    ·    %d silver before trade-in"%[e.Fleet.NAMES[i],e.Fleet.PRICES[i]],"quote",["hull",i])
		return
	var item_name:String=e.Fleet.NAMES[order_hull]
	if order_type=="refit":item_name="Coastal sloop refit"
	line(item_name+"    /    Inspect before signing")
	preview(order_hull,yards.made(a.ports[port].name,order_hull) if order_type=="hull" else (e.builder if order_type=="refit" and e.builder!="" else yards.CLASSIC[order_hull]))
	if order_type=="refit":
		line("Fitted to    /    "+specs(e,e.hull))
		yard_note("Hoist and reef the sail at 43%% per second, up from 33%%. Water aboard increases from %d to %d once."%[e.water,e.water+4])
		yard_note("Appearance, hull speed, hold, cargo and signed contracts stay the same.")
	else:
		line("Current    /    "+specs(e,e.hull))
		line("Proposed    /    "+specs(e,order_hull))
		if order_type=="hull":yard_note("Exchange your ship at the berth. Price %d silver with %d credited for your hull. Installed refits leave with that hull."%[e.Fleet.PRICES[order_hull],int(e.Fleet.PRICES[order_hull])-quoted_net])
		else:yard_note("Recover the ship held at the yard.")
	var reason:=""
	if e.money<quoted_net:reason="Insufficient silver."
	if order_type!="refit" and (e.carry_id!="" or e.transit_count()>0 or e.occupied()>e.Fleet.SLOTS[order_hull]):reason="Unload freight and check the new hold capacity first."
	if reason!="":line(reason)
	var buttons:=VBoxContainer.new();list.add_child(buttons)
	control(buttons,"Back to stock","cancel_order",0)
	control(buttons,"Confirm · "+("pay %d silver"%quoted_net if quoted_net>0 else ("receive %d silver"%-quoted_net if quoted_net<0 else "no charge")),"confirm_order",0,reason=="")
const Showcase=preload("res://ui/showcase.gd")
func preview(id:int,home:String):
	Showcase.present(self,id,home)
