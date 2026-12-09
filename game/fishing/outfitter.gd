extends Control
const Gear=preload("res://fishing/gear.gd")
const C=preload("res://ui/cinematic.gd")
const GROUPS=["Rod & reel","Holders","Line","Hooks","Floats","Sinkers","Bait","Lures","Leaders","Swivels"]
const KEYS={"Line":"line","Hooks":"hook","Floats":"float","Sinkers":"sinker","Bait":"bait","Lures":"bait","Leaders":"leader","Swivels":"swivel"}
var g
var e
var ui
var shop:=false
var group:="Rod & reel"
var selected:="MediumRod"
var rod_id:=0
var quantity:=1
var pack_size:=0
var last_purchase:=-1
var order_count:Label
var order_units:Label
var order_cost:Label
var order_spec:Label
var package_choices:Array=[]
var note:=""
var y:=0
var scroller:ScrollContainer
var last_scroll:=0
var location:=-1
var at_counter:=false

func setup(game):
	g=game;ui=g.ui;ui.root.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()

func open(counter:bool):
	e=g.econ;at_counter=counter;location=g.last_port
	g.page="tackle";g.journal_shade.show();ui.menu.hide();ui.summary.hide();ui.shade.hide();ui.hud.hide();g.desk.frame.hide()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	group="Rod & reel";selected="MediumRod";shop=counter;rod_id=maxi(0,g.angling.bag.selected)
	quantity=1;pack_size=0;note="";last_scroll=0
	show();move_to_front();refresh()

func close():
	hide()
	for child in get_children():child.queue_free()
	if at_counter:g.open_desk("shop")
	else:g.menu("pause")

func text(box:Control,title:String,pt:int=17,color:=C.WHITE,wrap:=false)->Label:
	var l:Label=ui.label(box,title,pt,color)
	if wrap:l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return l

func button(box:Control,caption:String,cb:Callable,active:=false,tex:Texture2D=null,height:=38)->Button:
	var b:Button=ui.button(box,caption,"")
	b.add_theme_stylebox_override("normal",C.frame("selected" if active else "row",10,4))
	b.add_theme_stylebox_override("hover",C.frame("selected",10,4))
	b.add_theme_stylebox_override("pressed",C.frame("selected",10,4))
	b.add_theme_constant_override("icon_max_width",minf(height-10.,60.))
	b.add_theme_font_override("font",C.display());b.add_theme_font_size_override("font_size",16)
	b.custom_minimum_size.y=height;b.icon=tex;b.clip_text=true
	b.add_theme_color_override("font_color",C.GOLD if active else C.WHITE)
	b.size_flags_horizontal=SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	return b

func row(box:Control,gap:=8)->HBoxContainer:
	var h:=HBoxContainer.new();box.add_child(h);h.add_theme_constant_override("separation",gap)
	return h

func pick(id:String):
	selected=id;quantity=1;pack_size=0;note="";refresh()

func choose_group(name_text:String):
	group=name_text;last_scroll=0;scroller=null
	for id in Gear.D.data.stock:
		if Gear.D.data.stock[id].group==group and Gear.available(e,location,id):pick(id);return

func refresh():
	if is_instance_valid(scroller):last_scroll=scroller.scroll_vertical
	for n in get_children():remove_child(n);n.queue_free()
	C.backdrop(self,"harbor" if shop else "deck",Color(.76,.8,.85))
	var page:=VBoxContainer.new();add_child(page)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,24)
	page.add_theme_constant_override("separation",12)
	var bar:=row(C.card(page,0,"rail",15,7),14)
	text(bar,"Port Royal Atlantic",23,C.GOLD)
	var spacer:=Control.new();bar.add_child(spacer);spacer.size_flags_horizontal=SIZE_EXPAND_FILL
	if at_counter:
		button(bar,"Fishing Shop",func():shop=true;note="";refresh(),shop,C.sprite("fish"))
		button(bar,"Equipment",func():shop=false;note="";refresh(),not shop,C.sprite("gear"))
	text(bar,g.atlas.ports[location].name,18)
	C.art(bar,C.sprite("coins"),30,28)
	text(bar,preload("res://provisions.gd").silver(roundi(e.money*2.))+" silver",19,C.GOLD)
	button(bar,"General Store" if at_counter else "Journal",close,false,C.sprite("back"))
	var content:=row(page,11);content.size_flags_vertical=SIZE_EXPAND_FILL
	if shop:market(content)
	else:equipment(content)
	if note!="":text(C.card(page,0,"rail",16,5),note,17,C.GOLD,true)

func preview(parent:Control,id:String,min_h:int)->Control:
	var panel:=Control.new();panel.custom_minimum_size.y=min_h
	parent.add_child(panel);panel.size_flags_vertical=SIZE_EXPAND_FILL;panel.clip_contents=true
	C.backdrop(panel,"deck",Color(.62,.68,.77))
	var tex:=Gear.icon(id,false,true)
	var art:=C.art(panel,tex,0,0)
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if Gear.D.data.stock[id].group=="Rod & reel":
		var vp:=SubViewport.new()
		vp.own_world_3d=true;vp.size=Vector2i(1280,850);vp.transparent_bg=true
		vp.msaa_3d=Viewport.MSAA_4X;vp.render_target_update_mode=SubViewport.UPDATE_ONCE
		panel.add_child(vp)
		var model:=preload("res://fishing/display.gd").object(id,0)
		vp.add_child(model)
		model.basis=Basis(Vector3.BACK,deg_to_rad(-59.))*Basis(Vector3.UP,-1.08)
		var cam:=Camera3D.new();vp.add_child(cam);cam.projection=Camera3D.PROJECTION_ORTHOGONAL
		cam.size=.48;cam.position=model.basis*Vector3(0.,.43,-.03)+Vector3.BACK*3.;cam.current=true
		var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color.TRANSPARENT
		env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#d3e4ff");env.ambient_light_energy=.65
		cam.environment=env
		for angle in [-32.,136.]:
			var sun:=DirectionalLight3D.new();vp.add_child(sun)
			sun.rotation_degrees=Vector3(-36.,angle,0.);sun.light_energy=1.18 if angle<0. else .75;sun.light_color=Color("#ffdeb0")
		var detail:=vp.get_texture()
		art.texture=detail;art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var full:=button(panel,"Full rod",func():
			art.texture=tex if art.texture==detail else detail
			art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED if art.texture==tex else TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		full.size=Vector2(112,34);full.position=Vector2(6,6)
		full.pressed.connect(func():full.text="Reel detail" if art.texture==tex else "Full rod")
	return panel

func market(parent:Control):
	var groups:=C.card(parent,185,"panel",9,10)
	text(groups,"Fishing Shop",23,C.GOLD);C.rule(groups)
	var choices:=C.card(parent,258,"panel",9,12)
	text(choices,group,21,C.GOLD);C.rule(choices)
	scroller=ScrollContainer.new();choices.add_child(scroller);scroller.size_flags_vertical=SIZE_EXPAND_FILL
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var list:=VBoxContainer.new();scroller.add_child(list);list.size_flags_horizontal=SIZE_EXPAND_FILL
	for cat in GROUPS:
		var first:=""
		for id in Gear.D.data.stock:
			var spec:Dictionary=Gear.D.data.stock[id]
			if spec.group!=cat or not Gear.available(e,location,id):continue
			if first=="":first=id
			if cat==group:
				var cost:int=Gear.quote(e,location,id,1).price
				var b:=button(list,"%s\n%s%d silver"%[spec.name.replace(" fishing rod"," rod").replace("Heavy offshore","Offshore"),"From " if group=="Bait" else "",cost],pick.bind(id),selected==id,Gear.icon(id),69)
				b.tooltip_text=spec.name;b.add_theme_font_size_override("font_size",15)
		if first!="":button(groups,cat,choose_group.bind(cat),cat==group,Gear.icon(first),41)
	scroller.set_deferred("scroll_vertical",last_scroll)
	var item:Dictionary=Gear.D.data.stock[selected]
	var hero:=C.card(parent,0,"tile",15,11)
	text(hero,item.name,28,C.WHITE,true)
	order_spec=text(hero,"" if group=="Bait" else item.spec,18,C.GOLD,true)
	preview(hero,selected,155)
	C.rule(hero)
	package_choices.clear()
	order_units=null
	if group=="Bait":
		var packages:=row(hero,6)
		for i in Gear.SIZES.size():
			var offer:=Gear.quote(e,location,selected,1,i)
			var label:="%s\n%d bait\n%d silver"%[Gear.SIZES[i],offer.units,offer.price]
			package_choices.append(button(packages,label,choose_package.bind(i),pack_size==i,null,88))
	else:
		var more:=row(hero)
		var shown:=0
		for id in Gear.D.data.stock:
			if Gear.D.data.stock[id].group==group and Gear.available(e,location,id):
				var side:=button(more,"",pick.bind(id),id==selected,Gear.icon(id),58)
				side.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER;side.tooltip_text=Gear.D.data.stock[id].name
				shown+=1
				if shown>=4:break
	var bio:=C.card(parent,256,"panel",15,12)
	text(bio,"Description",21,C.GOLD);C.rule(bio)
	var purpose:String={"Rod & reel":"Matched rod and reel. Add line, hook, connector, leader and bait or lure.","Holders":"Clamp to a clear caprail. Approach it on deck to put a rod in or take one out.","Line":"Breaking strain. Fit within the working load of your rod.","Hooks":"Match the hook number to your target in the Fishing Guide.","Floats":"For float fishing. Adjust the bait depth to reach feeding fish.","Sinkers":"Bottom fishing. Heavier weights reach deeper grounds.","Bait":"One portion per cast. Float or bottom fishing.","Lures":"Reusable until lost. Work the retrieve or tow astern.","Leaders":"Match your leader to your method.","Swivels":"Join the leader and line. Choose a connector suited to your rig."}[group]
	if group=="Bait" and item.rank>=10:purpose+=" Also suitable for trolling."
	text(bio,purpose,16,C.WHITE,true)
	C.rule(bio)
	if group=="Bait":
		text(bio,"In stock   ·   %d owned"%Gear.count(e,selected),17,C.GOLD,true)
	else:
		text(bio,"Specifications",20,C.GOLD);text(bio,item.spec,17,C.WHITE,true)
	if group=="Rod & reel":
		text(bio,"Working load  ·  Cast",16)
		text(bio,"Reel included",16,C.GOLD)
	elif group=="Sinkers":text(bio,"Reach   %d m"%[6,14,45,130,360][int(item.rank)-1])
	elif selected in Gear.D.data.baits:
		var fish:=PackedStringArray()
		for key in Gear.D.data.species:
			if Gear.D.data.species[key].preferences[Gear.D.data.baits.find(selected)]>0:fish.append(key)
			if fish.size()==2:break
		text(bio,"Targets",18,C.GOLD);text(bio,", ".join(fish),16,C.WHITE,true)
	var empty:=Control.new();bio.add_child(empty);empty.size_flags_vertical=SIZE_EXPAND_FILL
	if group=="Bait":order_units=text(bio,"",17,C.WHITE,true)
	order_cost=text(bio,"",20,C.GOLD,true)
	var q:=row(bio)
	button(q,"−",adjust.bind(-1));order_count=text(q,"",21);button(q,"+",adjust.bind(1))
	button(bio,"Purchase",buy,true,C.sprite("coins"),48)
	update_order()

func update_order():
	var bill:=Gear.quote(e,location,selected,quantity,pack_size)
	if bill.is_empty():return
	order_count.text=str(quantity)
	order_cost.text="Total   %d silver"%bill.cost
	if group=="Bait":
		order_spec.text="%s pack   ·   %d bait   ·   %d silver"%[Gear.SIZES[pack_size],bill.units,bill.price]
		order_units.text="%d %s   ·   %d bait"%[quantity,"pack" if quantity==1 else "packs",bill.total]

func choose_package(i:int):
	pack_size=i
	for j in package_choices.size():
		package_choices[j].add_theme_stylebox_override("normal",C.frame("selected" if i==j else "row",10,4))
	update_order()

func adjust(amount:int):
	quantity=clampi(quantity+amount,1,5 if group=="Rod & reel" else 64);update_order()

func buy():
	if not at_counter or not shop or g.page!="tackle" or g.last_port!=location:return
	if last_purchase==Engine.get_process_frames():return
	last_purchase=Engine.get_process_frames()
	note=Gear.purchase(e,location,selected,quantity,pack_size);g.write_save();refresh()

func switch_rod(i:int):
	rod_id=i;note="";refresh()

func change(s:Dictionary,m:int):
	Gear.change(e,s,m);g.write_save();note="";refresh()

func cycle(s:Dictionary,k:String):
	var list:=[]
	for id in Gear.D.data.stock:
		var item:Dictionary=Gear.D.data.stock[id]
		if KEYS.get(item.group,"")!=k or (Gear.count(e,id)<1 and s[k]!=id):continue
		if k=="bait" and ((s.method<2 and item.group=="Lures") or (s.method==2 and item.group!="Lures")):continue
		list.append(id)
	if list.size()<1 or (list.size()==1 and list[0]==s[k]):note="No spare "+k+" available. Visit the fishing shop at Provisions."
	else:
		var id:String=list[(list.find(s[k])+1)%list.size()]
		note="Fitted "+Gear.D.data.stock[id].name if Gear.fit(e,s,k,id) else "Retrieve the line first."
		g.write_save()
	refresh()

func equipment(parent:Control):
	var rods:Array=g.angling.bag.rods
	var list:=C.card(parent,229,"panel",12,14)
	text(list,"Rod Setups   %d / 5"%rods.size(),20,C.GOLD);C.rule(list)
	for i in rods.size():
		var s:Dictionary=rods[i]
		var where:String="Mounted" if s.holder>=0 else "In chest" if s.starter and not e.gear.pole else Gear.TYPES[s.method]
		button(list,"Setup %d\n%s"%[i+1,where],switch_rod.bind(i),i==rod_id,Gear.icon(s.rod),68)
	C.rule(list)
	text(list,"Spare holders   %d"%Gear.count(e,"RailHolder"),16,C.GOLD)
	text(list,"Use the rail on deck in Fishing Mode.",15,C.WHITE,true)
	var column:=VBoxContainer.new();parent.add_child(column);column.size_flags_horizontal=SIZE_EXPAND_FILL
	var hero:=C.card(column,0,"panel",18,12);hero.get_parent().size_flags_vertical=SIZE_EXPAND_FILL
	text(hero,"Fishing Equipment",29,C.GOLD);C.rule(hero)
	if rods.is_empty():
		text(hero,"Buy a rod and matching tackle at the fishing counter inside Provisions.",19,C.WHITE,true)
		C.art(hero,Gear.icon("LightPole",false,true),380,270);return
	var s:Dictionary=rods[rod_id]
	var locked:bool=not s.cast.is_empty() or s.holder>=0 or (s.starter and not e.gear.pole)
	var rod:Dictionary=Gear.D.data.stock[s.rod]
	var middle:=row(hero);middle.size_flags_vertical=SIZE_EXPAND_FILL
	var left:=VBoxContainer.new();middle.add_child(left);left.size_flags_horizontal=SIZE_EXPAND_FILL
	text(left,rod.name,24,C.WHITE,true)
	preview(left,s.rod,128)
	var specs:=C.card(middle,222,"rail",13,10)
	text(specs,"Specifications",20,C.GOLD);C.rule(specs)
	text(specs,"Matched reel   ·   %d%% drag"%(s.drag*100),16)
	text(specs,"Load   ·   Range",16,C.GOLD);text(specs,rod.spec,18)
	text(specs,"Retrieve   %d / 4"%s.speed,16)
	var methods:=row(column)
	for j in 4:button(methods,Gear.TYPES[j],change.bind(s,j),j==s.method).disabled=locked
	var deck:=C.card(column,0,"panel",10,10)
	text(deck,"Tackle Setup",21,C.GOLD)
	var slots:=row(deck,6)
	for k in Gear.fields(s):
		var slot:=C.card(slots,0,"tile",5,5)
		text(slot,k.capitalize(),16,C.GOLD).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var id:String=s[k]
		var tex=Gear.icon(id) if id!="" else null
		var b:=button(slot,"+" if id=="" else "",cycle.bind(s,k),false,tex,66)
		b.disabled=locked;b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var label_text:String=Gear.D.data.stock.get(id,{}).get("name","Choose")
		if k=="bait" and not Gear.fitted(k,id):label_text+=" × "+str(Gear.count(e,id))
		text(slot,label_text,15,C.WHITE,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var issue:=Gear.problem(s,e)
	text(deck,"Retrieve the rod and line to edit." if locked else "✓   Compatible setup     ·     Click a component to cycle owned gear." if issue=="" else issue,17,C.GOLD,true)
