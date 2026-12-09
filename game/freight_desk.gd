extends "res://desk.gd"
const Views=preload("res://ui/harbor_views.gd")
const Stores=preload("res://career/stores.gd")
const Weight = preload("res://ui/weight.gd")
const Marks=preload("res://package_marks.gd")
const Market=preload("res://provisions.gd")
const Ledger=preload("res://career/ledger.gd")
var catalog_hull:=-1
var source_yard:=-1
var portion:SpinBox
var selling:=false
var quantities:={}
var footer:HBoxContainer
var bill:Label
var check:Button
var confirm_offer:=-1
var abandon_choice:=-1
var last_view:=[]

func display(type:String,port:int,e,a):
	if is_instance_valid(footer):layout.remove_child(footer);footer.queue_free();footer=null;bill=null;check=null
	for child in bottom.get_children():
		if child!=caption:bottom.remove_child(child);child.queue_free()
	super.display(type,port,e,a)
	var office:bool=type=="clerk" and clerk_tab=="Freight"
	portrait.visible=not office and type in ["shop","clerk"]
	balance.text="%s silver · %d packages aboard" % [Market.silver(roundi(e.money*2.)),e.aboard()]
	if office:
		var idx:int=e.board.find_custom(func(item):return item.id==confirm_offer)
		for index in e.board.size():
			var o:Dictionary=e.board[index]
			var trip:float=a.length_between(port,o.dest)
			var tag:String="Local" if trip<12000 else "Coastal" if trip<38000 else "Long haul"
			var urgent:String=("   ·   Urgent" if o.bonus else "")+"   ·   Due in "+time_left(e.freight_window(o))
			var b:Button=control(list,"","review_offer",o.id)
			b.custom_minimum_size.y=105
			var body:=HBoxContainer.new();b.add_child(body)
			body.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_DISABLED
			body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,9)
			body.add_theme_constant_override("separation",12)
			var pic:=C.art(body,Views.at(a.ports[o.dest].name),132,79)
			pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
			var copy:=VBoxContainer.new();body.add_child(copy);copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			copy.alignment=BoxContainer.ALIGNMENT_CENTER;copy.add_theme_constant_override("separation",1)
			var head:=HBoxContainer.new();copy.add_child(head)
			var dest:Label=ui.label(head,a.ports[o.dest].name,20,C.WHITE);dest.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			dest.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			C.art(head,C.sprite("coins"),26,24)
			ui.label(head,"%d silver"%o.fee,22,C.GOLD)
			var line2:=HBoxContainer.new();copy.add_child(line2)
			if o.barrels<o.qty:C.art(line2,Views.package(false),30,26)
			if o.barrels>0:C.art(line2,Views.package(true),26,26)
			var product:Label=ui.label(line2,"%s  × %d   ·   %s"%[o.good.capitalize(),o.qty,Weight.pounds(o.qty*o.lb)],16,C.WHITE)
			product.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;product.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			ui.label(copy,"%s   ·   %.2f NM%s"%[tag,trip/1852.,urgent],15,C.GOLD if o.bonus else ui.SOFT)
			if index==maxi(idx,0):b.add_theme_stylebox_override("normal",C.frame("selected",11,6))
			else:b.add_theme_stylebox_override("hover",C.frame("panel",11,6))
			b.tooltip_text=a.ports[port].name+" → "+a.ports[o.dest].name+" · "+o.good.capitalize()+"\n%d crates, %d barrels · %s each · %d silver per package"%[o.qty-o.barrels,o.barrels,Weight.pounds(o.lb),o.rate+o.bonus]
			b.accessibility_name=b.tooltip_text
		if e.board.is_empty():line("All freight on this board has been booked.")
		else:
			var offer:Dictionary=e.board[maxi(idx,0)]
			shipment(offer,a,port,true)
			if idx<0:control(stage,"Review offer","review_offer",offer.id)
			else:
				var terms:String=("%d silver each including +%d urgent · all %d due within %s · late or incomplete pays 0."%[offer.rate+offer.bonus,offer.bonus,offer.qty,time_left(offer.window)]) if offer.bonus>0 else "%d silver per package delivered."%offer.rate
				describe(stage,terms if e.terms_at(port)[0]==0 else "Regional contract total · %d silver. %s"%[offer.fee,"Due within "+time_left(offer.window)+" · late urgent freight pays 0." if offer.bonus>0 else "Paid as packages arrive."],15)
				describe(stage,"Due "+Ledger.timestamp(get_parent(),e.now+e.freight_window(offer))+"  ·  On expiry, return payments and pay %d silver."%offer.fee,15,C.GOLD)
				control(stage,"Sign for %d silver"%offer.fee,"sign",idx)
				control(stage,"Back to offers","cancel_offer",0)
	elif type=="shop":
		clear(list)
		control(tabs,"Buy","market_tab",false,selling)
		control(tabs,"Fishing Shop","tackle",0)
		control(tabs,"Sell","market_tab",true,not selling)
		portrait.hide()
		var supply_rows:Dictionary=Market.rows(e,selling,port)
		quantities.clear()
		for key in supply_rows:
			var row:Dictionary=supply_rows[key]
			var pack:=C.card(list,0,"tile",10,7)
			var bar:=HBoxContainer.new();pack.add_child(bar)
			var icon:=TextureRect.new()
			var name_key:String={"food":"ration","candles":"candle"}.get(key,key)
			var fallback:String={"water":"thirst","food":"hunger","candles":"candle","bait":"bait","lantern":"lantern","chest":"chest","charcoal":"charcoal","cask":"cask"}.get(key,"fish" if selling else "gear")
			var item:Dictionary=e.pantry.bag[row.ids[0]] if selling else {"species":key,"cooked":false} if e.pantry.MARKETS.has(key) else {}
			var inventory=get_parent().inventory
			inventory.book=e
			icon.texture=inventory.art_for(name_key,{"item":item,"icon":fallback})
			icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			if row.has("good"):icon.texture=Views.package(str(a.goods[row.good][0]).to_lower().contains("barrel"))
			icon.custom_minimum_size=Vector2(54,52)
			bar.add_child(icon)
			var info:=VBoxContainer.new();bar.add_child(info);info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			var label:=Button.new();info.add_child(label);label.text=row.title;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			label.alignment=HORIZONTAL_ALIGNMENT_LEFT;label.add_theme_font_size_override("font_size",16)
			var unit:=Market.silver(row.half)+" silver each"
			if selling or row.has("good"):unit+="    ·    %d %s"%[row.limit,"held" if selling else "in stock"]
			describe(info,unit,14,ui.GOLD)
			var choose_item:=inspect_goods.bind(row,icon.texture,unit,key)
			label.pressed.connect(choose_item)
			if stage.get_child_count()==0 or key=="pole":choose_item.call()
			var count:=SpinBox.new()
			count.min_value=0
			count.max_value=row.limit
			count.update_on_text_changed=true
			count.custom_minimum_size.x=108
			bar.add_child(count)
			var subtotal:Label=ui.label(pack,"",14,ui.GOLD);subtotal.hide()
			subtotal.custom_minimum_size.x=89
			quantities[key]=count
			count.value_changed.connect(func(value):
				choose_item.call();subtotal.visible=value>0
				subtotal.text=Market.silver(Market.line_price(e,port,row,roundi(value)))+" silver"
				refresh_bill(e,port,supply_rows))
		if selling and supply_rows.is_empty():line("No fish in your bag.")
		footer=HBoxContainer.new()
		layout.add_child(footer)
		layout.move_child(footer,layout.get_child_count()-2)
		bill=ui.label(footer,"",15,ui.GOLD)
		bill.size_flags_horizontal=Control.SIZE_EXPAND_FILL;bill.add_theme_stylebox_override("normal",C.frame("rail",13,9))
		check=control(footer,"Confirm","checkout",0)
		control(footer,"Clear","market_clear",0)
		refresh_bill(e,port,supply_rows)
	elif type in ["catalog","awards","log","recovery"]:
		portrait.hide()
		var g=get_parent()
		if type=="catalog":
			var viewed:int=e.hull if catalog_hull<0 else catalog_hull
			preview(viewed,a.ports[source_yard].name if source_yard>=0 else Ledger.Yards.CLASSIC[viewed])
			control(tabs,"Local stock","book_page","yard")
			C.rule(tabs)
			describe(tabs,"All ships   ·   7",19,C.GOLD)
			var order:Dictionary=e.gear.get("ship_order",{})
			var offers:=ScrollContainer.new();tabs.add_child(offers);offers.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
			offers.custom_minimum_size.y=245
			var rates:=VBoxContainer.new();offers.add_child(rates);rates.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			if not order.is_empty():
				describe(rates,"%s to %s · ready %s"%[e.Fleet.NAMES[order.hull],a.ports[order.port].name,Ledger.timestamp(g,order.arrival)],14)
				control(rates,"Collect ship","collect_import",0,g.clock>=order.arrival and order.port==port)
			for hull in e.Fleet.NAMES.size():
				var tile:Button=control(list,e.Fleet.NAMES[hull]+("\n%d silver"%e.Fleet.PRICES[hull] if hull!=6 else "\nService vessel"),"catalog_hull",hull,hull!=viewed or catalog_hull<0)
				tile.icon=Showcase.icon(hull);tile.add_theme_constant_override("icon_max_width",73);tile.custom_minimum_size.y=62
				tile.add_theme_constant_override("h_separation",7)
				if hull==viewed:
					tile.add_theme_stylebox_override("normal",C.frame("selected",10,4))
					tile.add_theme_color_override("font_disabled_color",C.GOLD)
					tile.add_theme_stylebox_override("disabled",C.frame("selected",10,4))
					tile.add_theme_color_override("icon_disabled_color",Color.WHITE)
			if viewed==6:describe(rates,"Naval service vessel. Unavailable for civilian purchase.",15)
			else:
				describe(rates,"Shipbuilders",17,C.GOLD)
				for name in Ledger.Yards.HOME:
					if viewed not in Ledger.Yards.stock(name):continue
					var id:=Ledger.yard_index(a,name)
					if id==port:describe(rates,name+" · local stock",15);continue
					var b:Button=control(rates,name,"catalog_yard",id)
					b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;b.tooltip_text="Inspect delivery from "+name
					if source_yard==id:b.add_theme_stylebox_override("normal",C.frame("selected",8,5))
				if source_yard>=0:
					var q:=Ledger.offer(g,viewed,source_yard)
					if not q.is_empty():
						caption.text="Freight %d silver  ·  Ready at %s on %s  ·  60%% trade-in at collection"%[q.fee,a.ports[port].name,Ledger.timestamp(g,q.arrival)]
						var pay:Button=control(bottom,"Confirm order · %d silver"%q.total,"order_import",[viewed,source_yard],e.money>=q.total and order.is_empty() and e.commission.is_empty())
						pay.tooltip_text="Pay the order total in advance. Your current hull earns 60% trade-in at collection."
		elif type=="recovery":
			var quote:=Ledger.rescue(g,false)
			line(quote)
			if quote.begins_with("Move"):control(list,"Confirm local recovery","recover",0)
		elif type=="awards":
			Ledger.awards(g)
			if e.gear.achievements.is_empty():line("No milestones recorded yet.")
			for key in e.gear.achievements:line(key+" · "+Ledger.timestamp(g,e.gear.achievements[key]))
		else:
			var trips:Array=e.gear.get("voyages",[]).duplicate()
			trips.reverse()
			if trips.is_empty():line("Completed passages appear on arrival.")
			for trip in trips:
				yard_note("%s → %s%s · %s to %s · %.1f h · %.2f NM · %d packages · %d silver · contracts %s"%[a.ports[trip.from].name,a.ports[trip.to].name," (new port)" if trip.discovery else "",Ledger.timestamp(g,trip.start),Ledger.timestamp(g,trip.end),(trip.end-trip.start)/3600.,trip.m/1852.,trip.delivered,trip.earnings,str(trip.contracts)])
		if type!="catalog":control(tabs,"Manifest","book_page","manifest")
	elif type=="manifest":
		for item in [["Logbook","log"],["Achievements","awards"],["Grounding recovery","recovery"]]:control(tabs,item[0],"book_page",item[1])
		clear(list)
		var top:=HBoxContainer.new();list.add_child(top);top.add_theme_constant_override("separation",10)
		C.art(top,C.sprite("crate"),33,33)
		var section:Label=ui.label(top,"Active Contracts   ·   %d"%e.lots.size(),23,C.WHITE);section.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var limit:Label=ui.label(top,"Outstanding fines   %.1f silver"%e.gear.get("freight_debt",0.),17,C.GOLD);limit.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		describe(list,"Aboard   %s      /      Rated payload   %s"%[Weight.pounds(e.loaded_freight_lb()),Weight.grams(e.Fleet.SLOTS[e.hull]*30000.)],16,ui.SOFT)
		C.rule(list)
		if e.lots.is_empty():line("No freight booked.")
		if e.transit_count()>0:line("%d packages from the old hold will be set on the pier at your next berth." % e.transit_count())
		var selected_id:int=abandon_choice if abandon_choice>=0 else e.chosen
		var index:int=e.lots.find_custom(func(l):return l.id==selected_id)
		if e.lots.size()>0:shipment(e.lots[maxi(0,index)],a,port,false)
		for lot in e.lots:
			var selected:bool=e.lots[maxi(0,index)].id==lot.id
			var abroad:int=lot.get("origin",port) if lot.private else lot.dest
			var title_text:String="Private trade" if lot.private else a.ports[lot.origin].name+" → "+a.ports[lot.dest].name
			var choose:Button=control(list,"","choose",lot.id)
			choose.custom_minimum_size.y=104
			choose.tooltip_text=title_text+"  ·  "+lot.good.capitalize()
			choose.accessibility_name=choose.tooltip_text
			if selected:choose.add_theme_stylebox_override("normal",C.frame("selected",9,8))
			else:choose.add_theme_stylebox_override("hover",C.frame("panel",9,8))
			var face:=HBoxContainer.new();choose.add_child(face)
			face.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_DISABLED
			face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,9)
			face.add_theme_constant_override("separation",10)
			var view:=C.art(face,Views.at(a.ports[abroad].name),120,77);view.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
			var info:=VBoxContainer.new();face.add_child(info);info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			info.add_theme_constant_override("separation",1);info.alignment=BoxContainer.ALIGNMENT_CENTER
			var place_name:Label=ui.label(info,title_text,20,C.WHITE)
			place_name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			var freight:=HBoxContainer.new();info.add_child(freight)
			C.art(freight,Views.package(lot.get("barrels",0)>0),28,25)
			var title_good:Label=ui.label(freight,lot.good.capitalize(),16,C.WHITE)
			title_good.size_flags_horizontal=Control.SIZE_EXPAND_FILL;title_good.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			if not lot.private:
				C.art(freight,C.sprite("coins"),23,22);ui.label(freight,"%d silver"%lot.fee,18,C.GOLD)
			var staged:Label=ui.label(info,"%d staged  ·  %d aboard  ·  %d carried  ·  %d delivered"%[lot.staged,lot.aboard,lot.hand,lot.done],14,ui.SOFT)
			staged.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			choose.tooltip_text+="\n"+staged.text
			var aboard_lb:=0.
			for box in e.packages.values():
				if box.get("lot",-1)==lot.id and box.where in ["hold","deck","transit"]:aboard_lb+=box.lb
			var terms:="Aboard   "+Weight.pounds(aboard_lb)
			if not lot.private:
				terms+="    ·    Paid   %d silver"%lot.get("paid",0)
				terms+="    ·    Due   "+Ledger.timestamp(get_parent(),lot.deadline) if lot.get("deadline",-1.)>=0. else "    ·    No deadline"
			describe(list,terms,15,C.GOLD)
			var detail:="Lost %d   ·   Overboard %d   ·   On the pier %d"%[lot.get("lost",0),lot.get("water",0),lot.get("shore",0)]
			if lot.get("bonus",0)>0:
				detail+="   ·   All %d due in %s · %d silver"%[lot.qty,time_left(lot.deadline-e.now),lot.fee] if e.now<=lot.deadline else "   ·   Expired · cargo recalled"
			var actions:=HBoxContainer.new();list.add_child(actions)
			var numbers:=describe(actions,detail,14,ui.SOFT);numbers.size_flags_horizontal=Control.SIZE_EXPAND_FILL;numbers.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			if not lot.private:
				if abandon_choice==lot.id:
					line("Close this contract and surrender its remaining packages?")
					var confirm:=HBoxContainer.new();list.add_child(confirm)
					control(confirm,"Confirm abandonment","abandon_confirm",lot.id)
					control(confirm,"Keep contract","abandon_cancel",0)
				else:control(actions,"Abandon contract","abandon_review",lot.id)
			list.add_child(HSeparator.new())
	elif type=="yard":
		control(tabs,"Worldwide catalog","book_page","catalog")
		for b in list.get_children():
			if b is Button:ui.Style.mark(b,"ship")

	if not stage.get_child_count():
		still(stage,C.load_plate("harbor" if type in ["clerk","shop"] else "deck"),190)
		describe(stage,a.ports[port].name,23,C.GOLD);C.rule(stage)
		describe(stage,e.Fleet.NAMES[e.hull],20)
		side_by_side(stage,"On board",Weight.pounds(e.loaded_freight_lb()))
		side_by_side(stage,"Booked","%d packages"%e.occupied())
		side_by_side(stage,"Voyages",str(e.gear.get("voyages",[]).size()))
		side_by_side(stage,"Balance",Market.silver(roundi(e.money*2.))+" silver")
	if type in ["shop","clerk"]:
		var view:=[type,clerk_tab,selling,confirm_offer]
		if view!=last_view:scroll.scroll_vertical=0
		last_view=view

func time_left(seconds:float) -> String:
	var minutes:=ceili(maxf(0,seconds)/60.)
	if minutes>=1440:return "%dd %dh"%[minutes/1440,(minutes%1440)/60]
	if minutes<60:return "%d min"%minutes
	return "%dh %02dm"%[floori(float(minutes)/60.),minutes%60]

func merchandise(port,e,a):
	for good in e.stocks[port]:
		if e.stocks[port][good]<=0:continue
		var cost:int=e.price(port,good,true)
		control(list,"%s · %d in stock · %d silver / %s"%[str(good).capitalize(),e.stocks[port][good],cost,str(a.goods[good][0]).to_lower()],"buy",good,e.money>=cost)


func basket()->Dictionary:
	var result:={}
	for key in quantities:
		if quantities[key].value>0:result[key]=roundi(quantities[key].value)
	return result

func refresh_bill(e,port:int,stock:Dictionary):
	if not is_instance_valid(bill):return
	var total:=0
	var selected:=basket()
	for key in selected:total+=Market.line_price(e,port,stock[key],selected[key])
	var funds:=roundi(e.money*2.)
	var after:=funds+(total if selling else -total)
	bill.text="Total %s silver   ·   Balance after %s"%[Market.silver(total),Market.silver(after) if after>=0 else "insufficient funds"]
	check.disabled=selected.is_empty() or after<0

func inspect_goods(row:Dictionary,picture:Texture2D,unit:String,key:String):
	clear(stage);describe(stage,row.title,23,C.GOLD);C.rule(stage)
	var scene:=PanelContainer.new();stage.add_child(scene);scene.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	C.backdrop(scene,"harbor",Color("#8b8c92"))
	C.art(scene,picture,0,265)
	C.rule(stage);describe(stage,unit,19)
	var notes={"water":"Drinking water for the voyage.","food":"A ration from the ship’s stores.","pole":"Equip on deck near open water.","hook":"Retrieve drifting barrels.","lantern":"Hang on board with a candle.","cask":"Collect at the merchant’s pickup point.","chest":"Physical storage with 27 slots.","charcoal":"Fuel for the ship’s grill.","bait":"Used when casting a fishing line.","candles":"Replace a spent candle.","coat":"A warm layer for cold weather.","mallet":"Clear ice from the deck."}
	if row.has("good"):describe(stage,"Commercial freight   ·   Collect at Receiving A",16,C.GOLD)
	elif notes.has(key):describe(stage,notes[key])
	if row.limit==0:describe(stage,"Already owned or unavailable",16,C.GOLD)
	if quantities.has(key):side_by_side(stage,"Quantity",str(roundi(quantities[key].value)))

func shipment(lot:Dictionary,a,port:int,office:bool):
	var from_id:int=lot.get("origin",port)
	var target:int=lot.get("dest",-1)
	var private_trade:bool=lot.get("private",false)
	still(stage,Views.at(a.ports[from_id if target<0 else target].name),131 if office else 123)
	var route_name:String="Private trade" if private_trade else a.ports[from_id].name+" → "+a.ports[target].name
	var heading:=describe(stage,route_name,22,C.GOLD)
	heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	C.rule(stage)
	var goods:=HBoxContainer.new();stage.add_child(goods)
	goods.add_theme_constant_override("separation",10)
	var count:int=lot.get("qty",0)
	var barrels:int=lot.get("barrels",0)
	if barrels<count:C.art(goods,Views.package(false),65,55)
	if barrels>0:C.art(goods,Views.package(true),45,55)
	var cargo:=VBoxContainer.new();goods.add_child(cargo);cargo.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cargo.alignment=BoxContainer.ALIGNMENT_CENTER
	describe(cargo,lot.good.capitalize(),19,C.WHITE)
	describe(cargo,"%d crates  ·  %d barrels"%[count-barrels,barrels],16,ui.SOFT)
	if lot.has("lb"):
		side_by_side(stage,"Unit weight",Weight.pounds(lot.lb))
		side_by_side(stage,"Total weight",Weight.pounds(lot.lb*count))
	if not private_trade and target>=0:
		side_by_side(stage,"Distance","%.2f NM"%(a.length_between(from_id,target)/1852.))
		C.rule(stage)
		var pay:=HBoxContainer.new();stage.add_child(pay);pay.alignment=BoxContainer.ALIGNMENT_CENTER
		C.art(pay,C.sprite("coins"),38,32)
		ui.label(pay,"%d silver"%lot.fee,26,C.GOLD)
		if not office:
			var label:=describe(stage,"Route Overview",18,C.WHITE);label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			var chart:=preload("res://ui/route_card.gd").new();stage.add_child(chart);chart.display(a,from_id,target)
	if not office and private_trade:
		side_by_side(stage,"Aboard",str(lot.aboard))
