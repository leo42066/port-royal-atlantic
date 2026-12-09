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
var strip:=HBoxContainer.new()
func summary_stat(label:String,value:String):
	var tile:=PanelContainer.new();strip.add_child(tile);tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override("panel",game.ui.Style.box(Color("#15283b"),Color("#aa895566"),1,12,6))
	var col:=VBoxContainer.new();tile.add_child(col)
	game.ui.label(col,label,12,game.ui.GOLD)
	game.ui.label(col,value,20).add_theme_font_override("font",game.ui.title_font)
func overview(id:String):
	clear(strip);strip.visible=id=="statistics"
	if not strip.visible:return
	var e=game.econ;var total=e.career.totals
	summary_stat("VOYAGES",str(e.gear.get("voyages",[]).size()))
	summary_stat("FREIGHT DELIVERED",Weight.pounds(total.get("freight_lb",0)))
	summary_stat("TOTAL EARNED",silver(total.get("earned",0)))
	summary_stat("SPECIES LANDED","%d / %d"%[e.gear.get("catch_record",{}).size(),Catalog.SPECIES.size()])
	summary_stat("PORTS VISITED",str(e.seen.size()))

func setup(g):
	game=g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mouse_filter=Control.MOUSE_FILTER_IGNORE
	page_box=PanelContainer.new();add_child(page_box)
	page_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	page_box.offset_left=-556;page_box.offset_right=556;page_box.offset_top=-321;page_box.offset_bottom=321
	page_box.add_theme_stylebox_override("panel",game.ui.panel_style(Color("#162e32f9")))
	game.ui.Style.inlay(page_box)
	var column:=VBoxContainer.new();page_box.add_child(column)
	heading=game.ui.label(column,"",29,game.ui.GOLD)
	column.add_child(strip);column.add_child(HSeparator.new())
	var body:=HBoxContainer.new();body.add_theme_constant_override("separation",20);column.add_child(body);body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	tabs=VBoxContainer.new();tabs.custom_minimum_size.x=178;body.add_child(tabs)
	scroll=ScrollContainer.new();scroll.follow_focus=true;body.add_child(scroll);scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	list=VBoxContainer.new();scroll.add_child(list);list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",5)
	var back:Button=game.ui.button(column,"Back to pause menu   [Esc]","");back.pressed.connect(func():game.menu("pause"))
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
	move_to_front();page_box.show();heading.text={"reputation":"Regional reputation","statistics":"Career statistics","fishing_guide":"Fishing Guide"}[id]
	clear(tabs);clear(list);scroll.scroll_vertical=0;overview(id)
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
			var b:Button=game.ui.button(tabs,item,"");b.custom_minimum_size.y=30;b.disabled=item==category;game.ui.Style.current(b)
			b.pressed.connect(select_group.bind(item))
		display_stats()
	for button in tabs.get_children():
		if button is Button and not button.disabled:button.grab_focus();break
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
	game.ui.label(list,"Species landed · %d / %d"%[landed,rows.size()],18,game.ui.GOLD)
	var note:Label=game.ui.label(list,"Jamaica is in the Tropical Atlantic. The Great Lakes, St. Lawrence and Mississippi are freshwater fisheries.",15,game.ui.SOFT)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	for row in rows:
		var strip:=HBoxContainer.new();list.add_child(strip)
		var icon:=TextureRect.new();strip.add_child(icon)
		icon.texture=game.inventory.meal_icon(row.name,false)
		icon.custom_minimum_size=Vector2(103,53)
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var details:=VBoxContainer.new();strip.add_child(details);details.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var status:="Landed" if int(catches.get(row.name,0))>0 else "Still to catch"
		game.ui.label(details,"%s   ·   %s"%[row.name,status],17,game.ui.GOLD if status=="Landed" else game.ui.INK)
		var water:Label=game.ui.label(details,row.regions+"  ·  "+row.tip,15,game.ui.SOFT)
		water.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		list.add_child(HSeparator.new())

func select_group(item:String):
	category=item;show_tab("statistics")

func pair(title:String,value:String):
	var h:=HBoxContainer.new();list.add_child(h);h.custom_minimum_size.y=30
	if h.get_index()%2==0:h.draw.connect(func():h.draw_rect(Rect2(Vector2.ZERO,h.size),Color("#7188a11c")))
	var left:Label=game.ui.label(h,title,16,game.ui.SOFT);left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	game.ui.label(h,value,16,game.ui.GOLD)

func display_reputations():
	var rec=game.econ.career
	var areas:Array=rec.Geography.data.regions.keys()
	for town in game.atlas.ports:
		var area:String=rec.region(town)
		if not areas.has(area):areas.append(area)
	areas.sort()
	for name in areas:
		var score:int=rec.points(name);var history:Dictionary=rec.reputations.get(name,{})
		pair(name,rec.label(score))
		var bar:=ProgressBar.new();bar.custom_minimum_size.y=7;bar.show_percentage=false;bar.value=rec.progress(score);list.add_child(bar)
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
