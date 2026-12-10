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
var focus_slot:="bait"
var options:VBoxContainer
var tile_buttons:={}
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
	focus_slot="bait"
	show();move_to_front();refresh()

func close():
	g.angling.stream.plan(g.angling.bag)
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
	b.add_theme_constant_override("icon_max_width",minf(height-10.,54.))
	b.add_theme_font_override("font",C.display());b.add_theme_font_size_override("font_size",16)
	b.custom_minimum_size.y=height;b.icon=tex;b.expand_icon=true;b.clip_text=true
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
	tile_buttons.clear()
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
	var choices:=C.card(parent,281,"panel",9,12)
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
				var b:=button(list,"%s\n%s%d silver"%[spec.name,"From " if group=="Bait" else "",cost],pick.bind(id),selected==id,Gear.icon(id),69)
				b.tooltip_text=spec.name+"   ·   "+Gear.detail(id);b.add_theme_font_size_override("font_size",14 if spec.name.length()>21 else 15);b.expand_icon=true
		if first!="":button(groups,cat,choose_group.bind(cat),cat==group,Gear.icon(first),41)
	scroller.set_deferred("scroll_vertical",last_scroll)
	var item:Dictionary=Gear.D.data.stock[selected]
	var hero:=C.card(parent,0,"tile",15,11)
	text(hero,item.name,28,C.WHITE,true)
	order_spec=text(hero,"" if group=="Bait" else Gear.detail(selected),18,C.GOLD,true)
	preview(hero,selected,138)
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
	if group=="Bait":purpose=Gear.detail(selected)+". One portion per cast."
	if selected=="TrollingFeather":purpose="Tow astern with a trolling leader. Reusable until lost."
	elif group=="Lures":purpose="Retrieve actively or troll astern. Reusable until lost."
	text(bio,purpose,16,C.WHITE,true)
	C.rule(bio)
	if group=="Bait":
		text(bio,"In stock   ·   %d owned"%Gear.count(e,selected),17,C.GOLD,true)
	else:
		text(bio,"Specifications",20,C.GOLD);text(bio,Gear.detail(selected),17,C.WHITE,true)
	if group=="Rod & reel":
		text(bio,"Length  ·  Working load",16)
		text(bio,"Reel included",16,C.GOLD)
	elif selected in Gear.D.data.baits:
		var targets:=Gear.targets(selected,e,location)
		if targets!="":
			text(bio,"Targets",18,C.GOLD);text(bio,targets,15,C.WHITE,true)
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
	if locked(s) or s.method==m:return
	Gear.change(e,s,m);g.write_save();focus_slot="leader" if s.leader=="" else "bait";note="";refresh()

const HEADINGS={"rod":"Rod & reel","line":"Line","hook":"Hook","float":"Float","sinker":"Sinker","swivel":"Swivel","leader":"Leader","bait":"Bait / lure"}
func locked(s:Dictionary)->bool:
	return s.holder>=0 or not s.cast.is_empty() or (s.starter and not e.gear.pole)

func exchange(index:int):
	var rods:Array=g.angling.bag.rods
	if index==rod_id or not index in range(rods.size()):return
	var a:Dictionary=rods[rod_id]
	var b:Dictionary=rods[index]
	if locked(a) or locked(b):return
	# Reel and pole are a single owned assembly. Keep the legacy chest flag with the pole.
	for k in ["rod","starter"]:
		var old=a[k];a[k]=b[k];b[k]=old
	g.write_save();switch_rod(rod_id)

func fit_item(k:String,id:String):
	var s:Dictionary=g.angling.bag.rods[rod_id]
	if locked(s) or k!=focus_slot or s[k]==id or Gear.reason(s,k,id)!="":return
	if Gear.fit(e,s,k,id):
		g.write_save();note="";refresh()

func select_slot(k:String):
	focus_slot=k
	for key in tile_buttons:
		tile_buttons[key].add_theme_stylebox_override("normal",C.frame("selected" if key==k else "row",9,4))
	populate()

func populate():
	for child in options.get_children():options.remove_child(child);child.queue_free()
	var s:Dictionary=g.angling.bag.rods[rod_id]
	var k:=focus_slot
	var active:String=s[k]
	text(options,HEADINGS[k],23,C.GOLD)
	if active!="":
		text(options,Gear.D.data.stock[active].name,19,C.WHITE,true)
		text(options,Gear.detail(active),15,C.GOLD,true)
	else:text(options,"Empty fitting",17,C.WHITE)
	C.rule(options)
	if locked(s):
		text(options,"Take the rod from its holder, retrieve the line or move your pole out of storage to edit.",16,C.WHITE,true)
		return
	if k=="rod":
		text(options,"The reel is matched to the rod. Swap the pair with another idle setup. Each setup keeps its tackle.",16,C.WHITE,true)
		for j in g.angling.bag.rods.size():
			var alt:Dictionary=g.angling.bag.rods[j]
			var label:String=Gear.D.data.stock[alt.rod].name
			var b:=button(options,"Setup %d   ·   %s\n%s"%[j+1,Gear.detail(alt.rod),label],exchange.bind(j),j==rod_id,Gear.icon(alt.rod),61)
			b.disabled=locked(alt) or j==rod_id
			b.add_theme_font_size_override("font_size",15)
		return
	text(options,"Select to fit   ·   Owned gear",16,C.GOLD)
	var sc:=ScrollContainer.new();options.add_child(sc)
	sc.size_flags_vertical=SIZE_EXPAND_FILL;sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var list:=VBoxContainer.new();sc.add_child(list);list.size_flags_horizontal=SIZE_EXPAND_FILL
	var available:=0
	for id in Gear.D.data.stock:
		var item:Dictionary=Gear.D.data.stock[id]
		if KEYS.get(item.group,"")!=k:continue
		var n:=Gear.count(e,id)
		if n==0 and id!=active:continue
		var reason:=Gear.reason(s,k,id)
		var fitted:bool=active==id
		var label:String=item.name
		if not Gear.fitted(k,id) or not fitted:label+="  × %d"%n
		var tag:String=reason if reason!="" else ("Fitted" if fitted else Gear.detail(id))
		if not fitted and reason=="":available+=1
		var b:=button(list,label+"\n"+tag,fit_item.bind(k,id),fitted,Gear.icon(id),65)
		b.name="Choice_"+id
		b.disabled=fitted or reason!=""
		b.tooltip_text=item.name+"   ·   "+Gear.detail(id)+"\n"+reason
		b.add_theme_color_override("font_disabled",C.GOLD if fitted else Color("#d4afa0"))
		b.add_theme_font_size_override("font_size",14 if tag.length()>25 else 16)
	if not available:text(options,"No compatible spare. Visit Provisions > Fishing Shop.",15,C.GOLD,true)

func equipment(parent:Control):
	var rods:Array=g.angling.bag.rods
	rod_id=clampi(rod_id,0,maxi(0,rods.size()-1))
	var list:=C.card(parent,198,"panel",10,12)
	text(list,"Rod setups   %d / 5"%rods.size(),20,C.GOLD);C.rule(list)
	for i in 5:
		if i>=rods.size():
			var blank:=button(list,"Setup %d\nVacant"%[i+1],func():pass,false,null,70)
			blank.disabled=true;blank.add_theme_color_override("font_disabled",Color("#a2b3bb"))
			continue
		var rig:Dictionary=rods[i]
		var state:String="Mounted" if rig.holder>=0 else "In chest" if rig.starter and not e.gear.pole else "Line out" if not rig.cast.is_empty() else Gear.TYPES[rig.method]
		var b:=button(list,"Setup %d\n%s"%[i+1,state],switch_rod.bind(i),rod_id==i,Gear.icon(rig.rod),70)
		b.name="Setup%d"%[i+1];b.tooltip_text=Gear.D.data.stock[rig.rod].name
	C.rule(list)
	text(list,"Spare holders   %d"%Gear.count(e,"RailHolder"),16,C.GOLD)
	text(list,"Fit a holder at the rail in Fishing Mode.",15,C.WHITE,true)
	var column:=VBoxContainer.new();parent.add_child(column);column.size_flags_horizontal=SIZE_EXPAND_FILL
	var hero:=C.card(column,0,"panel",12,9);hero.get_parent().size_flags_vertical=SIZE_EXPAND_FILL
	if rods.is_empty():
		text(hero,"Fishing Equipment",25,C.GOLD)
		text(hero,"Buy a matched rod and reel at Provisions > Fishing Shop to fill your first setup.",18,C.WHITE,true)
		C.art(hero,Gear.icon("MediumRod",false,true),350,300);return
	var s:Dictionary=rods[rod_id]
	var rod:Dictionary=Gear.D.data.stock[s.rod]
	var top:=row(hero)
	text(top,rod.name,23,C.GOLD)
	var pad:=Control.new();top.add_child(pad);pad.size_flags_horizontal=SIZE_EXPAND_FILL
	text(top,Gear.detail(s.rod),17,C.WHITE)
	preview(hero,s.rod,116)
	text(hero,"Matched reel    ·    Drag %d%%    ·    Speed %d / 4"%[roundi(s.drag*100.),s.speed],16,C.WHITE)
	var methods:=row(column,5)
	for j in 4:
		var m:=button(methods,Gear.TYPES[j],change.bind(s,j),j==s.method,null,36)
		m.name="Method%d"%j;m.disabled=locked(s);m.alignment=HORIZONTAL_ALIGNMENT_CENTER
	var deck:=C.card(column,0,"panel",10,9)
	text(deck,"Tackle setup",20,C.GOLD)
	var grid:=GridContainer.new();grid.columns=4;deck.add_child(grid)
	var slots:=Gear.fields(s)
	if focus_slot!="rod" and not focus_slot in slots:focus_slot="bait"
	for k in HEADINGS:
		var allowed:bool=k=="rod" or k in slots
		var key:String=s[k] if allowed else ""
		var title:String=HEADINGS[k]
		var line2:String="Choose" if allowed else ("Float rig only" if k=="float" else "Bottom only")
		if key!="":
			line2=Gear.D.data.stock[key].name
			if k=="rod":line2="Matched pair"
			if k=="bait" and not Gear.fitted(k,key):title+=" ×%d"%Gear.count(e,key)
		var tile:=button(grid,"",select_slot.bind(k),focus_slot==k,null,91)
		tile_buttons[k]=tile;tile.name="Slot_"+k;tile.disabled=not allowed
		var stack:=VBoxContainer.new();tile.add_child(stack);stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
		stack.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,5)
		stack.add_theme_constant_override("separation",0)
		var heading:=text(stack,title,15,C.GOLD if allowed else Color("#98a5a6"))
		heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		heading.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var art:=C.art(stack,Gear.icon(key) if key!="" else C.sprite("gear"),1,40)
		art.mouse_filter=MOUSE_FILTER_IGNORE;art.modulate.a=1. if key!="" else .25
		var detail:=text(stack,line2,13,C.WHITE)
		detail.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;detail.mouse_filter=Control.MOUSE_FILTER_IGNORE
		detail.clip_text=true;detail.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		tile.tooltip_text=line2+("   ·   "+Gear.detail(key) if key!="" else "")
	var issue:=Gear.problem(s,e)
	var message:=text(deck,"Retrieve the rod and line to edit." if locked(s) else ("Compatible setup" if issue=="" else issue),16,C.GOLD if issue=="" else Color("#ffb18d"),true)
	message.name="Compatibility"
	options=C.card(parent,316,"panel",13,12)
	populate()
