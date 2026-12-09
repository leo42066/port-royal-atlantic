extends Control
const Catalog=preload("res://fishing/catalog.gd")
const Weight=preload("res://ui/weight.gd")
const Fisheries=preload("res://career/fisheries.gd")
const PAGES={"reputation":"Reputation","statistics":"Statistics","fishing_guide":"Fishing Guide"}
const GROUPS=["Sailing","Freight","Fishing","Finances","Survival","Exploration","Species records"]
var game
var category:="Sailing"
var receipt:PanelContainer
var sequence:Tween
var notices:Array=[]
var page_box:PanelContainer
var scroll:ScrollContainer
var list:VBoxContainer
var tabs:VBoxContainer
var heading:Label
const C=preload("res://ui/cinematic.gd")
var strip:=HBoxContainer.new()
var header:HBoxContainer
var main:VBoxContainer
var stats:HBoxContainer
var hero:VBoxContainer
var selected_species:="Mahi-mahi"
var buttons:={}
var plate:VBoxContainer
var nav:VBoxContainer
var overview_row:=HBoxContainer.new()
var honours:=HBoxContainer.new()
var subhead:Label

func band_title(parent:Control,title:String,key:String):
	var row:=HBoxContainer.new();parent.add_child(row);row.add_theme_constant_override("separation",8)
	C.art(row,C.sprite(key),26,24)
	var t:Label=game.ui.label(row,title,20,C.WHITE)
	t.add_theme_font_override("font",C.display())
	t.size_flags_horizontal=SIZE_EXPAND_FILL;t.clip_text=true
	t.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	return row

func summary_stat(parent:Control,label:String,value:String,key:String):
	if parent.get_child_count():parent.add_child(VSeparator.new())
	var line:=HBoxContainer.new();parent.add_child(line);line.size_flags_horizontal=SIZE_EXPAND_FILL
	line.add_theme_constant_override("separation",8)
	C.art(line,C.sprite(key),41,43)
	var col:=VBoxContainer.new();line.add_child(col);col.size_flags_horizontal=SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation",0)
	game.ui.label(col,label,16,C.WHITE)
	var amount:Label=game.ui.label(col,value,23,C.WHITE)
	amount.tooltip_text=value;amount.clip_text=true;amount.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	amount.resized.connect(func():
		var pt:=23
		while pt>14 and C.display().get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>amount.size.x:pt-=1
		amount.add_theme_font_size_override("font_size",pt)
	)

func overview(id:String):
	for container in [strip,overview_row,honours]:
		clear(container);container.visible=id=="statistics";container.add_theme_constant_override("separation",8)
	subhead.visible=id=="statistics"
	if not strip.visible:return
	var e=game.econ;var total:Dictionary=e.career.totals
	var leg:Dictionary=e.gear.get("leg",{})
	var active_sea:=maxf(0.,game.clock-float(leg.start)) if leg.has("start") else 0.
	var panel:=C.card(strip,0,"panel",16,9)
	var band:=HBoxContainer.new();panel.add_child(band);band.add_theme_constant_override("separation",10)
	summary_stat(band,"Voyages",str(int(total.get("voyages",0))),"wheel")
	summary_stat(band,"Contracts",str(int(total.get("completed",0))),"crate")
	summary_stat(band,"Cargo Delivered",Weight.pounds(total.get("freight_lb",0)),"cask")
	summary_stat(band,"Total Earnings",silver(total.get("earned",0)),"coins")
	summary_stat(band,"Time at Sea",hours(float(total.get("sea_s",0.))+active_sea),"clock")

func crest(parent:Control):
	var badge:=Control.new();parent.add_child(badge);badge.custom_minimum_size=Vector2(102,86)
	badge.draw.connect(func():
		var center:=badge.size*.5
		for side in [-1.,1.]:
			for i in 10:
				var angle:=.21+i*.215
				var axis:=Vector2(side*sin(angle),cos(angle))
				var point:=center+axis*37.
				var tangent:=Vector2(side*cos(angle),-sin(angle))
				badge.draw_line(point,point+tangent*8.,Color("#d7a34f"),1.3,true)
				for s in [-1.,1.]:
					var tip:Vector2=point+tangent*11.+axis*6.*s
					var fold:Vector2=point+tangent*4.+axis*5.*s
					badge.draw_colored_polygon(PackedVector2Array([point,fold,tip,point+tangent*7.+axis*s]),Color("#f1ce76") if s>0. else Color("#b47e32"))
		badge.draw_texture_rect(game.ui.Bridge.symbol("anchor"),Rect2(center-Vector2(26,31),Vector2(52,55)),false)
	)

func status_cards():
	var e=game.econ;var rec=e.career
	var region:String=rec.region(game.atlas.ports[game.last_port])
	var standing:int=rec.points(region)
	var card:=C.card(overview_row,0,"panel",15,10);card.add_theme_constant_override("separation",4)
	band_title(card,"Progression","ship");card.add_child(HSeparator.new())
	var row:=HBoxContainer.new();card.add_child(row);row.size_flags_vertical=SIZE_EXPAND_FILL
	crest(row)
	var status:=VBoxContainer.new();row.add_child(status);status.size_flags_horizontal=SIZE_EXPAND_FILL
	status.add_theme_constant_override("separation",2);status.alignment=BoxContainer.ALIGNMENT_CENTER
	var area:Label=game.ui.label(status,region+"  ·  Regional standing",15)
	area.clip_text=true;area.tooltip_text=area.text
	game.ui.label(status,rec.LEVELS[rec.level(standing)],30,C.WHITE)
	game.ui.Bridge.meter(status,Color("#e3a03a"),13).value=rec.progress(standing)
	game.ui.label(status,"Tier progress  %d%%     ·     %d / 500 points"%[rec.progress(standing),standing],15)
	var other:=C.card(overview_row,0,"panel",15,10);other.add_theme_constant_override("separation",3)
	band_title(other,"Reputation Overview","flag");other.add_child(HSeparator.new())
	var regions:Array=[region]
	var known:Array=rec.Geography.data.regions.keys()
	known.sort_custom(func(a,b):return rec.points(a)>rec.points(b) if rec.points(a)!=rec.points(b) else a<b)
	for name in known:
		if not regions.has(name):regions.append(name)
	for name in regions.slice(0,5):
		var points:int=rec.points(name)
		var bar:=HBoxContainer.new();other.add_child(bar);bar.add_theme_constant_override("separation",7)
		C.art(bar,C.sprite("flag"),16,16)
		var tag:Label=game.ui.label(bar,name,15);tag.custom_minimum_size.x=151
		tag.clip_text=true;tag.tooltip_text=name;tag.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		game.ui.Bridge.meter(bar,[Color("#cd5333"),Color("#d88d38"),Color("#d3b952"),Color("#96c14b"),Color("#49b671")][rec.level(points)],10).value=points/5.
		var tier:Label=game.ui.label(bar,"%s  ·  %d"%[rec.LEVELS[rec.level(points)],points],14)
		tier.custom_minimum_size.x=129;tier.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		bar.tooltip_text="%d of 500 reputation points"%points

func cargo_ring(parent:Control,t:Dictionary):
	var card:=C.card(parent,0,"panel",13,9)
	card.get_parent().size_flags_stretch_ratio=1.07
	band_title(card,"Cargo by Type","crate");card.add_child(HSeparator.new())
	var section:=HBoxContainer.new();card.add_child(section);section.size_flags_vertical=SIZE_EXPAND_FILL
	var ring:=Control.new();section.add_child(ring);ring.size_flags_horizontal=SIZE_EXPAND_FILL
	var a:=int(t.get("crates",0));var b:=int(t.get("barrels",0));var total:=a+b
	var keys:=[Color("#4f93cf"),Color("#f0af44")]
	ring.draw.connect(func():
		var center:Vector2=ring.size*.5
		var r:=minf(center.x,center.y)-6.
		if r<8.:return
		var mid:=r*.81
		ring.draw_arc(center,mid,0.,TAU,100,Color("#192c3e"),r*.38,true)
		var start:=-PI*.5
		for i in 2:
			var angle:=TAU*float([a,b][i])/maxf(1.,total)
			if angle>.0:
				ring.draw_arc(center,mid,start,start+angle,100,keys[i],r*.36,true)
				ring.draw_arc(center,r*.979,start,start+angle,100,keys[i].lightened(.54),1.4,true)
				ring.draw_line(center+Vector2.from_angle(start)*r*.62,center+Vector2.from_angle(start)*r,Color("#03131b"),1.4,true)
			start+=angle
		ring.draw_string(C.display(),center+Vector2(-r,1),str(total),HORIZONTAL_ALIGNMENT_CENTER,2*r,20,C.WHITE)
		ring.draw_string(C.Face,center+Vector2(-r,18),"Packages",HORIZONTAL_ALIGNMENT_CENTER,2*r,14,C.WHITE)
	)
	var legend:=VBoxContainer.new();section.add_child(legend);legend.alignment=BoxContainer.ALIGNMENT_CENTER
	for i in 2:
		var amount:int=[a,b][i]
		var label:=HBoxContainer.new();legend.add_child(label)
		var swatch:=ColorRect.new();swatch.color=keys[i];label.add_child(swatch);swatch.custom_minimum_size=Vector2(11,11);swatch.size_flags_vertical=SIZE_SHRINK_CENTER
		game.ui.label(label,["Crates","Barrels"][i],16)
		game.ui.label(legend,"%d   ·   %s"%[amount,pct(amount,total)],15,C.GOLD)
		if i==0:legend.add_child(HSeparator.new())

func earnings(parent:Control):
	var card:=C.card(parent,0,"panel",14,9);card.get_parent().size_flags_stretch_ratio=1.12
	band_title(card,"Earnings Over Time","career");card.add_child(HSeparator.new())
	var trips:Array=game.econ.gear.get("voyages",[]).slice(-12)
	var graph:=Control.new();card.add_child(graph);graph.size_flags_vertical=SIZE_EXPAND_FILL
	graph.custom_minimum_size.y=97
	graph.draw.connect(func():
		var top:=1.
		for trip in trips:top=maxf(top,trip.earnings)
		var unit:=pow(10.,floorf(log(top/4.)/log(10.)))
		top=maxf(4.,ceilf(top/(4.*unit))*unit*4.)
		var left:=maxf(32.,C.Face.get_string_size(str(int(top)),HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+10.)
		var w:=graph.size.x-left-6.;var h:=graph.size.y-32.
		for k in 5:
			var y:=10.+h*k/4.
			graph.draw_line(Vector2(left,y),Vector2(left+w,y),Color("#b3c6c34d"))
			graph.draw_string(C.Face,Vector2(0,y+4.),str(roundi(top*(4-k)/4.)),HORIZONTAL_ALIGNMENT_RIGHT,left-6,13,C.WHITE)
		var prev:=Vector2.ZERO
		for j in trips.size():
			var p:=Vector2(left+(j+.5)*w/trips.size(),10.+h*(1.-trips[j].earnings/top))
			graph.draw_line(Vector2(p.x,10.),Vector2(p.x,h+10.),Color("#c6b39630"))
			if j:
				for k in 12:
					var upper:=float(k)/12.;var lower:=float(k+1)/12.
					var bottom:=Vector2(0,h+10.)
					var pbot:=Vector2(p.x,bottom.y);var prevbot:=Vector2(prev.x,bottom.y)
					if (prevbot.y-prev.y)+(pbot.y-p.y)>.01:
						var points:=PackedVector2Array([prev.lerp(prevbot,upper),p.lerp(pbot,upper)])
						if pbot.y-p.y>.01:points.append(p.lerp(pbot,lower))
						if prevbot.y-prev.y>.01:points.append(prev.lerp(prevbot,lower))
						graph.draw_colored_polygon(points,Color(1.,.62,.12,.49-.43*upper))
				graph.draw_line(prev,p,Color("#ffc94f40"),5.,true);graph.draw_line(prev,p,C.GOLD,2.,true)
			graph.draw_circle(p,5.,Color("#ffbd4240"));graph.draw_circle(p,3.1,Color("#fff0b3"))
			if trips.size()<8 or j%2==0:graph.draw_string(C.Face,Vector2(p.x-16,h+29),str(int(game.econ.gear.get("voyages",[]).size())-trips.size()+j+1),HORIZONTAL_ALIGNMENT_CENTER,32,13,C.WHITE)
			prev=p
	)
	var foot:Label=game.ui.label(card,"Silver per voyage  ·  Last %d"%trips.size() if trips.size() else "No completed voyages yet",14,C.GOLD)
	foot.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func overview_card():
	status_cards()
	var title:HBoxContainer=band_title(plate,"Voyage Statistics" if category=="Sailing" else category,["ship","crate","fish","coins","heart","pin","book"][GROUPS.find(category)])
	title.name="CategoryTitle";plate.move_child(title,0)
	cargo_ring(stats,game.econ.career.totals);earnings(stats)
	var awards:=C.card(honours,0,"panel",13,8);awards.add_theme_constant_override("separation",3)
	var achieved:Dictionary=game.econ.gear.get("achievements",{})
	band_title(awards,"Key Achievements    ·    %d"%achieved.size(),"career")
	var row:=HBoxContainer.new();awards.add_child(row);row.add_theme_constant_override("separation",10)
	if achieved.is_empty():
		var empty:Label=game.ui.label(row,"No achievements recorded yet",16);empty.size_flags_horizontal=SIZE_EXPAND_FILL
	for key in achieved.keys().slice(-3):
		var nameplate:=C.card(row,0,"row",9,4)
		var pair:=HBoxContainer.new();nameplate.add_child(pair)
		C.art(pair,C.sprite(["ship","wheel","flag"][row.get_child_count()-1]),31,29)
		var tag:Label=game.ui.label(pair,str(key),16)
		tag.size_flags_horizontal=SIZE_EXPAND_FILL;tag.clip_text=true;tag.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;tag.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;tag.tooltip_text=str(key)
	var more:Button=game.ui.button(row,"View All Achievements  ›","")
	more.pressed.connect(func():game.resume();game.open_desk("manifest");game.desk_cmd("book_page","awards"))
func setup(g):
	game=g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mouse_filter=Control.MOUSE_FILTER_IGNORE
	page_box=PanelContainer.new();add_child(page_box)
	C.screen(page_box)
	main=VBoxContainer.new();page_box.add_child(main);main.add_theme_constant_override("separation",9)
	var body:=HBoxContainer.new();body.add_theme_constant_override("separation",10);main.add_child(body);body.size_flags_vertical=SIZE_EXPAND_FILL
	nav=C.card(body,198,"rail",12,15)
	game.ui.label(nav,"Career",26,game.ui.GOLD);C.rule(nav)
	tabs=VBoxContainer.new();nav.add_child(tabs)
	var back:Button=game.ui.button(nav,"Back   [Esc]","");back.pressed.connect(func():game.menu("pause"))
	game.ui.Style.mark(back,"back")
	var column:=VBoxContainer.new();body.add_child(column);column.size_flags_horizontal=SIZE_EXPAND_FILL
	heading=game.ui.label(column,"",32);heading.add_theme_constant_override("outline_size",4);heading.add_theme_color_override("font_outline_color",Color("#050b16"))
	subhead=game.ui.label(column,"Voyages, cargo and regional standing across the world",15,C.WHITE)
	subhead.add_theme_constant_override("outline_size",4);subhead.add_theme_color_override("font_outline_color",Color("#03101c"))
	column.add_theme_constant_override("separation",6)
	column.add_child(strip);column.add_child(overview_row)
	stats=HBoxContainer.new();column.add_child(stats);stats.size_flags_vertical=SIZE_EXPAND_FILL
	stats.add_theme_constant_override("separation",9)
	column.add_child(honours)
	plate=C.card(stats,0,"panel",12,9)
	scroll=ScrollContainer.new();scroll.follow_focus=true;plate.add_child(scroll);scroll.size_flags_vertical=SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	list=VBoxContainer.new();scroll.add_child(list);list.size_flags_horizontal=SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",4)
	page_box.hide()
	receipt=PanelContainer.new();add_child(receipt)
	receipt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	receipt.offset_left=-232;receipt.offset_right=232;receipt.offset_top=55
	receipt.mouse_filter=Control.MOUSE_FILTER_IGNORE
	receipt.add_theme_stylebox_override("panel",game.ui.panel_style(Color("#142e32f5")));receipt.hide()

func clear(parent:Node):
	for child in parent.get_children():parent.remove_child(child);child.queue_free()
func close_page():page_box.hide()
func reset_receipts():
	notices.clear()
	if sequence:sequence.kill()
	receipt.hide()

func show_tab(id:String):
	move_to_front();page_box.show();heading.text={"reputation":"Regional reputation","statistics":"Career Statistics","fishing_guide":"Fishing Guide"}[id]
	if is_instance_valid(header):main.remove_child(header);header.queue_free()
	header=C.header(main,game,id);main.move_child(header,0)
	for child in stats.get_children().slice(1):stats.remove_child(child);child.queue_free()
	if plate.has_node("CategoryTitle"):
		var caption=plate.get_node("CategoryTitle");plate.remove_child(caption);caption.queue_free()
	if plate.has_node("Tiers"):
		var tier=plate.get_node("Tiers");plate.remove_child(tier);tier.queue_free()
	if plate.has_node("GuideCount"):
		var counter=plate.get_node("GuideCount");plate.remove_child(counter);counter.queue_free()
	if plate.has_node("GuideBack"):
		var old=plate.get_node("GuideBack");plate.remove_child(old);old.queue_free()
	clear(tabs);clear(list);buttons.clear();scroll.scroll_vertical=0;overview(id)
	plate.get_parent().custom_minimum_size.x=320 if id=="fishing_guide" else 0
	plate.get_parent().size_flags_horizontal=SIZE_FILL if id=="fishing_guide" else SIZE_EXPAND_FILL
	nav.get_parent().visible=id!="fishing_guide"
	nav.get_parent().size_flags_vertical=SIZE_SHRINK_BEGIN
	nav.get_child(0).text="Career"
	if id=="statistics":overview_card()
	for item in PAGES:
		var tab:Button=game.ui.button(tabs,PAGES[item],"");tab.disabled=item==id
		game.ui.Style.current(tab);game.ui.Style.mark(tab,{"reputation":"flag","statistics":"stats","fishing_guide":"fish"}[item])
		tab.pressed.connect(game.menu_cmd.bind(item))
	if id=="reputation":
		display_reputations()
	elif id=="fishing_guide":
		display_fishing_guide()
	else:
		tabs.add_child(HSeparator.new())
		for item in GROUPS:
			var b:Button=game.ui.button(tabs,item,"");b.custom_minimum_size.y=36;game.ui.Style.mark(b,["ship","crate","fish","coins","heart","pin","book"][GROUPS.find(item)]);b.disabled=item==category;game.ui.Style.current(b)
			b.pressed.connect(select_group.bind(item))
		display_stats()
	for button in tabs.get_children():
		if button is Button and not button.disabled:button.add_theme_stylebox_override("focus",game.ui.Style.box(Color.TRANSPARENT,C.GOLD,1))
	if id=="fishing_guide":
		var bar:=scroll.get_v_scroll_bar()
		bar.focus_mode=Control.FOCUS_ALL
		bar.grab_focus()

func display_fishing_guide():
	var catches:Dictionary=game.econ.gear.get("catch_record",{})
	var rows:=Fisheries.guide_rows()
	var landed:=0
	for row in rows:
		if int(catches.get(row.name,0))>0:landed+=1
	var counter:Label=game.ui.label(plate,"Species landed · %d / %d"%[landed,rows.size()],18,game.ui.GOLD)
	counter.name="GuideCount";plate.move_child(counter,0)
	hero=C.card(stats)
	var info:=C.card(stats,310,"panel",15,13)
	for row in rows:
		var btn:=Button.new();list.add_child(btn);btn.custom_minimum_size.y=59
		btn.toggle_mode=true;btn.tooltip_text=row.name;buttons[row.name]=btn
		var strip:=HBoxContainer.new();btn.add_child(strip);strip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		strip.offset_left=9;strip.offset_right=-8;strip.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_DISABLED
		C.art(strip,game.inventory.meal_icon(row.name,false),69,48)
		var status:="Landed" if int(catches.get(row.name,0))>0 else "Still to catch"
		var lab:Label=game.ui.label(strip,"%s · %s"%[row.name,status],16,game.ui.GOLD if status=="Landed" else game.ui.INK)
		lab.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;lab.size_flags_horizontal=SIZE_EXPAND_FILL;lab.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		btn.pressed.connect(show_species.bind(row,info))

	var first:int=rows.find_custom(func(row):return row.name==selected_species)
	show_species(rows[maxi(first,0)],info)
	var back:Button=game.ui.button(plate,"Back to pause menu   [Esc]","")
	back.pressed.connect(func():game.menu("pause"))
	back.name="GuideBack"

func show_species(row:Dictionary,info:VBoxContainer):
	selected_species=row.name
	for key in buttons:buttons[key].set_pressed_no_signal(key==selected_species)
	clear(hero);clear(info)
	var spec:Array=Catalog.SPECIES[row.name]
	var e=game.econ
	scroll.ensure_control_visible.call_deferred(buttons[selected_species])
	var nav_row:=HBoxContainer.new();hero.add_child(nav_row)
	var names:=buttons.keys();var idx:=names.find(selected_species)
	for direction in [-1,1]:
		var candidate:Button=buttons[names[posmod(idx+direction,names.size())]]
		var arrow:=Button.new();nav_row.add_child(arrow);arrow.text="‹" if direction==-1 else "›"
		arrow.add_theme_font_size_override("font_size",25);arrow.custom_minimum_size.x=40
		arrow.tooltip_text=candidate.tooltip_text;arrow.pressed.connect(func():candidate.pressed.emit())
		if direction==-1:
			var nameplate:Label=game.ui.label(nav_row,row.name,25,C.GOLD)
			nameplate.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;nameplate.size_flags_horizontal=SIZE_EXPAND_FILL
			nameplate.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;nameplate.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	C.rule(hero)
	var panel:=PanelContainer.new();hero.add_child(panel);panel.add_theme_stylebox_override("panel",C.frame("tile",3,3))
	panel.size_flags_vertical=SIZE_EXPAND_FILL
	var sea:=ColorRect.new();panel.add_child(sea);sea.mouse_filter=Control.MOUSE_FILTER_IGNORE
	sea.material=specimen_light()
	var center:=Control.new();panel.add_child(center);center.clip_contents=true
	var gear=preload("res://fishing/gear.gd")
	var species_data:Dictionary=gear.D.data.species[row.name]
	var picture:=C.art(center,gear.icon(species_data.id,false,true),0,0)
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_vertical=SIZE_EXPAND_FILL
	var ground:=HBoxContainer.new();hero.add_child(ground)
	C.art(ground,C.sprite("pin"),24,23);game.ui.label(ground,"Fishing Grounds",21,C.GOLD)
	flow(hero,row.regions);C.rule(hero)
	var suggested:=PackedStringArray()
	for i in species_data.preferences.size():
		if species_data.preferences[i]==2:suggested.append(gear.D.data.stock[gear.D.data.baits[i]].name)
	flow(hero,"Hook %d  ·  %s  ·  %s"%[species_data.hook,species_data.layer,", ".join(suggested)])
	var months:=PackedStringArray()
	for j in species_data.peak:months.append(["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"][int(j)-1])
	flow(hero,"Year-round" if months.is_empty() else ("Available  " if species_data.off==0 else "Peak  ")+" · ".join(months))
	game.ui.label(info,"Species Information",21,C.GOLD);C.rule(info)
	flow(info,"Base silver   ·   Raw %d    Grilled %d"%[Catalog.price(row.name),Catalog.price(row.name,true)])
	var waters:="Freshwater" if "Great Lakes" in row.regions or "St. Lawrence" in row.regions or "Mississippi" in row.regions else "Saltwater"
	var number:int=e.gear.get("catch_record",{}).get(row.name,0)
	for data in [["Length","%d – %d cm"%[spec[1],spec[2]],"fish"],["Weight",Weight.grams(spec[3])+" – "+Weight.grams(spec[4]),"crate"],["Habitat",waters,"pin"],["Caught",str(number),"hook"],["Heaviest",Weight.grams(e.career.heaviest[row.name]) if e.career.heaviest.has(row.name) else "No record","career"]]:
		if data[0]=="Caught":
			C.rule(info);game.ui.label(info,"Catch Record",21,C.GOLD)
		var field:=HBoxContainer.new();info.add_child(field)
		C.art(field,C.sprite(data[2]),22,21)
		var key:Label=game.ui.label(field,data[0],16,game.ui.SOFT);key.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		flow(info,data[1])
	C.rule(info)
	game.ui.label(info,"Landed" if number>0 else "Still to catch",18,C.GOLD)

func flow(parent:Control,text:String):
	var lab:Label=game.ui.label(parent,text,16);lab.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func select_group(item:String):
	category=item;show_tab("statistics")

func pair(title:String,value:String):
	var h:=HBoxContainer.new();list.add_child(h);h.custom_minimum_size.y=22 if strip.visible else 30
	h.draw.connect(func():h.draw_line(Vector2(0,h.size.y),h.size,Color('#cfb78745'),1.))
	var left:Label=game.ui.label(h,title,15 if strip.visible else 16,game.ui.INK);left.size_flags_horizontal=Control.SIZE_EXPAND_FILL;left.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var amount:Label=game.ui.label(h,value,15 if strip.visible else 16,game.ui.GOLD)
	if strip.visible and C.Face.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x>138.:
		amount.custom_minimum_size.x=140;amount.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var gap:=Control.new();gap.custom_minimum_size.x=5;h.add_child(gap)

func display_reputations():
	var rec=game.econ.career
	var areas:Array=rec.Geography.data.regions.keys()
	for town in game.atlas.ports:
		var area:String=rec.region(town)
		if not areas.has(area):areas.append(area)
	areas.sort()
	var legend:=HBoxContainer.new();plate.add_child(legend);legend.name="Tiers"
	for i in rec.LEVELS.size():
		var p:=C.card(legend,0,"rail",6,7);var badge:=C.art(p,C.sprite(["flag","book","wheel","ship","coins"][i]),28,26)
		var l:Label=game.ui.label(p,rec.LEVELS[i],15,C.GOLD);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		game.ui.label(p,"Pay %+d%%"%rec.TERMS[i][0],14).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	for name in areas:
		var score:int=rec.points(name);var history:Dictionary=rec.reputations.get(name,{})
		pair(name,rec.label(score)+"    ·    %d / 500"%score)
		var bar=game.ui.Bridge.meter(list,Color("#b9cf54") if score>=200 else Color("#e7984c"),9);bar.value=score/5.
		var rate:Array=rec.terms(name)
		game.ui.label(list,"Pay %+d%%   ·   Sales %+d%%   ·   Purchases %+d%%     |     %d completed   ·   %d failed   ·   %d abandoned"%[rate[0],rate[1],rate[2],history.get("completed",0),history.get("failed",0),history.get("abandoned",0)],14,game.ui.SOFT)
		list.add_child(HSeparator.new())

func hours(value:float)->String:return "%dh %02dm"%[floori(value/3600.),floori(value/60.)%60]
func pct(a:float,b:float)->String:return "%.1f%%"%(100.*a/b) if b>0. else "—"
func display_stats():
	var e=game.econ;var rec=e.career;var t:Dictionary=rec.totals
	var catches:Dictionary=e.gear.get("catch_record",{})
	var caught:=0;var known:=0
	for name in Catalog.SPECIES:
		var count:=int(catches.get(name,0));caught+=count
		if count>0:known+=1
	var leg:Dictionary=e.gear.get("leg",{})
	var rows:Dictionary={}
	match category:
		"Sailing":
			rows={"Distance sailed":"%.2f NM"%((float(t.get("metres",0.))+float(leg.get("m",0.)))/1852.),"Time sailing under way":hours(float(t.get("underway_s",0.))+float(leg.get("underway_s",0.))),"Highest speed":"%.2f kn"%maxf(t.get("top_kn",0.),leg.get("top_kn",0.)),"Longest completed voyage":"%.2f NM"%(float(t.get("longest_voyage_m",0.))/1852.),"Longest voyage duration":hours(t.get("longest_voyage_s",0.)),"Completed voyages":int(t.get("voyages",0)),"Unique ports visited":e.seen.size(),"Total port visits":int(t.get("visits",0)),"Successful dockings":int(t.get("dockings",0)),"Ships purchased":int(t.get("ships_bought",0)),"Ships sold":int(t.get("ships_sold",0)),"Ships currently owned":1}
		"Freight":
			var accepted:int=t.get("accepted",0);var done:int=t.get("completed",0)
			rows={"Contracts accepted":accepted,"Contracts completed":done,"Contracts failed":int(t.get("failed",0)),"Contracts abandoned":int(t.get("abandoned",0)),"Completion / accepted":pct(done,accepted),"Crates delivered":int(t.get("crates",0)),"Barrels delivered":int(t.get("barrels",0)),"Weight delivered":Weight.pounds(t.get("freight_lb",0)),"Freight income":silver(t.get("freight_income",0)),"Highest-paying completed contract":silver(t.get("largest_contract",0)),"Longest completed contract":"%.2f NM"%float(t.get("longest_freight_nm",0.))}
		"Fishing":
			rows={"Casts":int(t.get("casts",0)),"Fish hooked":int(t.get("hooked",0)),"Fish caught":caught,"Fish lost":int(t.get("lost",0)),"Landed / hooks tracked":pct(t.get("landed_since",0),t.get("hooked",0)),"Species caught":"%d / %d"%[known,Catalog.SPECIES.size()],"Heaviest catch":("—" if rec.record_species=="" else rec.record_species+" · "+Weight.grams(rec.heaviest[rec.record_species])),"Total catch weight recorded":Weight.grams(t.get("caught_g",0)),"Fish sold":int(t.get("fish_sold",0)),"Fishing income":silver(t.get("fish_income",0)),"Fish grilled":int(t.get("fish_grilled",0)),"Fish consumed":int(t.get("fish_eaten",0))}
		"Finances":
			rows={"Lifetime silver earned":silver(t.get("earned",0)),"Lifetime silver spent":silver(t.get("spent",0)),"Freight earnings":silver(t.get("freight_income",0)),"Fishing earnings":silver(t.get("fish_income",0)),"Commodity sales":silver(t.get("commodity_income",0)),"Ship purchases and import fees":silver(t.get("ship_spent",0)),"Provision expenditure":silver(t.get("provision_spent",0)),"Highest recorded balance":silver(t.get("high_balance",0)),"Current balance":silver(e.money)}
		"Survival":
			var active_sea:=maxf(0.,game.clock-float(leg.start)) if leg.has("start") else 0.
			rows={"Food consumed":int(t.get("food_consumed",0)),"Drinks consumed":"%.2f"%float(t.get("water_consumed",0)),"Meals cooked":int(t.get("meals_cooked",0)),"Charcoal measures used":int(t.get("charcoal",0)),"Bait consumed":int(t.get("bait",0)),"Time at sea":hours(float(t.get("sea_s",0.))+active_sea)}
		"Exploration":
			var areas:Dictionary={};var maxed:=0
			for id in e.seen:areas[rec.region(game.atlas.ports[int(id)])]=true
			for name in rec.reputations:if rec.points(name)==500:maxed+=1
			rows={"Unique ports discovered":e.seen.size(),"Regions visited":areas.size(),"Fish species discovered":known,"Highest regional reputation":rec.label(rec.highest_points),"Regions at maximum reputation":maxed}
		"Species records":
			var names:Array=Catalog.SPECIES.keys();names.sort()
			for name in names:rows[name]="%d caught  ·  %s"%[int(catches.get(name,0)),Weight.grams(rec.heaviest[name]) if rec.heaviest.has(name) else "—"]
	for key in rows:pair(key,str(rows[key]))
func silver(n:float)->String:return ("%d" % int(n) if n==floorf(n) else "%.1f"%n)+" silver"

func queue_notice(data:Dictionary):
	notices.append(data.duplicate(true))
	if not receipt.visible:next_notice()
func next_notice():
	if notices.is_empty():receipt.hide();return
	clear(receipt);var data:Dictionary=notices.pop_front()
	var rec=game.econ.career;var col:=VBoxContainer.new();receipt.add_child(col);receipt.show();move_to_front()
	game.ui.label(col,"Contract "+str(data.status)+"  ·  "+data.origin+" → "+data.destination,18,game.ui.GOLD)
	game.ui.label(col,"%d silver paid   ·   %s reputation %+d%%"%[data.paid,data.area,data.change],16,game.ui.INK)
	game.ui.label(col,rec.label(data.before)+"  →  "+rec.label(data.after),15,game.ui.SOFT)
	var bar:=ProgressBar.new();bar.show_percentage=false;bar.custom_minimum_size.y=10;col.add_child(bar);bar.value=rec.progress(data.before)
	sequence=create_tween()
	if rec.level(data.before)!=rec.level(data.after):
		var rise:bool=data.change>0
		game.ui.label(col,("Advanced to " if rise else "Demoted to ")+rec.LEVELS[rec.level(data.after)],15,game.ui.GOLD)
		sequence.tween_property(bar,"value",100. if rise else 0.,.55)
		sequence.tween_callback(bar.set_value.bind(0. if rise else 100.))
	sequence.tween_property(bar,"value",float(rec.progress(data.after)),.85)
	sequence.tween_interval(4.5);sequence.tween_callback(next_notice)

# Static underwater lighting for the guide. It only draws behind the selected specimen.
static var specimen_material:ShaderMaterial
static func specimen_light()->ShaderMaterial:
	if specimen_material:return specimen_material
	var shader:=Shader.new()
	shader.code="""shader_type canvas_item;
	float rand(vec2 p){return fract(sin(dot(p,vec2(43.29,51.474)))*4537.37);}
	void fragment(){
		vec2 p=UV;
		float x=p.x-.24*(1.-p.y);
		float shafts=pow(.5+.5*cos(31.*x+1.7*sin(16.*x)),4.)*.055+pow(.5+.5*sin(111.*x+5.*sin(13.*x)),6.)*.028;
		float light=clamp(1.-length(vec2(1.43*(p.x-.48),p.y+.055)),0.,1.);
		vec3 ocean=mix(vec3(.013,.039,.084),vec3(.04,.34,.44),light);
		ocean+=vec3(.64,1.,.98)*shafts*(1.-p.y)*light*2.;
		float dust=rand(floor(p*vec2(420.,230.)));
		ocean+=(dust-.5)*.018+step(.9984,dust)*.25*light;
		ocean*=1.-.46*pow(clamp(length((p-.5)*1.46),0.,1.),3.);
		COLOR=vec4(ocean,1.);
	}"""
	specimen_material=ShaderMaterial.new();specimen_material.shader=shader
	return specimen_material
