extends "res://desk.gd"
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

func display(type:String,port:int,e,a):
	if is_instance_valid(footer):layout.remove_child(footer);footer.queue_free();footer=null;bill=null;check=null
	super.display(type,port,e,a)
	var office:bool=type=="clerk" and clerk_tab=="Freight"
	portrait.visible=not office and type in ["shop","clerk"]
	frame.offset_left=-555 if office or type in ["manifest","fishing_guide"] else -424
	frame.offset_right=-frame.offset_left
	frame.offset_top=-324 if office else -271
	frame.offset_bottom=-frame.offset_top
	balance.text="%s silver · %d packages aboard" % [Market.silver(roundi(e.money*2.)),e.aboard()]
	if office:
		clear(list)
		for index in e.board.size():
			var o:Dictionary=e.board[index]
			if o.id==confirm_offer:
				var detail: String=("%d silver each including +%d urgent · all %d due within %s · late or incomplete pays 0."%[o.rate+o.bonus,o.bonus,o.qty,time_left(o.window)]) if o.bonus>0 else "%d silver per package delivered."%o.rate
				line(detail if e.terms_at(port)[0]==0 else "Regional contract total · %d silver. %s"%[o.fee,"Due within "+time_left(o.window)+"; late urgent freight pays 0." if o.bonus>0 else "Paid as packages arrive."])
				var bar:=HBoxContainer.new()
				list.add_child(bar)
				control(bar,"Sign for %d silver"%o.fee,"sign",index)
				control(bar,"Back to offers","cancel_offer",0)
			else:
				var trip:float=a.length_between(port,o.dest)
				var tag:String="Local" if trip<12000 else "Coastal" if trip<38000 else "Long haul"
				var urgent: String=" · URGENT +%d each"%o.bonus if o.bonus else ""
				var b:Button=control(list,"%s  →  %s   ·   %s   ·   %s   ·   %d silver%s"%[o.good.capitalize(),a.ports[o.dest].name,tag,Weight.pounds(o.qty*o.lb),o.fee,urgent],"review_offer",o.id)
				b.custom_minimum_size.y=30
				var marks=Marks.new()
				marks.crates=o.qty-o.barrels
				marks.barrels=o.barrels
				b.add_child(marks)
				marks.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
				marks.offset_top=-12
				marks.offset_bottom=12
				marks.offset_left=-111
				marks.offset_right=-2
				b.tooltip_text="%d crates, %d barrels · %s each · %d silver per package"%[marks.crates,marks.barrels,Weight.pounds(o.lb),o.rate+o.bonus]
		if e.board.is_empty(): line("All freight on this board has been booked.")
	elif type=="shop":
		clear(list)
		control(tabs,"Buy","market_tab",false,selling)
		control(tabs,"Sell","market_tab",true,not selling)
		portrait.hide()
		var supply_rows:Dictionary=Market.rows(e,selling,port)
		quantities.clear()
		for key in supply_rows:
			var row:Dictionary=supply_rows[key]
			var bar:=HBoxContainer.new()
			list.add_child(bar)
			var icon:=TextureRect.new()
			var name_key:String={"food":"ration","candles":"candle"}.get(key,key)
			var fallback:String={"water":"thirst","food":"hunger","candles":"candle","bait":"bait","lantern":"lantern","chest":"chest","charcoal":"charcoal","cask":"cask"}.get(key,"fish" if selling else "gear")
			var item:Dictionary=e.pantry.bag[row.ids[0]] if selling else {"species":key,"cooked":false} if e.pantry.MARKETS.has(key) else {}
			var inventory=get_parent().inventory
			inventory.book=e
			icon.texture=inventory.art_for(name_key,{"item":item,"icon":fallback})
			icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.custom_minimum_size=Vector2(32,32)
			bar.add_child(icon)
			var label:Label=ui.label(bar,row.title,15)
			label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			ui.label(bar,Market.silver(row.half)+" silver each",14)
			if selling or row.has("good"):ui.label(bar,"%d %s"%[row.limit,"held" if selling else "in stock"],14)
			var count:=SpinBox.new()
			count.min_value=0
			count.max_value=row.limit
			count.update_on_text_changed=true
			count.custom_minimum_size.x=108
			bar.add_child(count)
			var subtotal:Label=ui.label(bar,"0 silver",14,ui.GOLD)
			subtotal.custom_minimum_size.x=89
			quantities[key]=count
			count.value_changed.connect(func(value):
				subtotal.text=Market.silver(Market.line_price(e,port,row,roundi(value)))+" silver"
				refresh_bill(e,port,supply_rows))
		if selling and supply_rows.is_empty():line("No fish in your bag.")
		footer=HBoxContainer.new()
		layout.add_child(footer)
		layout.move_child(footer,layout.get_child_count()-2)
		bill=ui.label(footer,"",15,ui.GOLD)
		bill.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		check=control(footer,"Confirm","checkout",0)
		control(footer,"Clear","market_clear",0)
		refresh_bill(e,port,supply_rows)
	elif type in ["catalog","awards","log","recovery","fishing_guide"]:
		portrait.hide()
		var g=get_parent()
		if type=="catalog":
			control(tabs,"Local stock","book_page","yard")
			var order:Dictionary=e.gear.get("ship_order",{})
			if not order.is_empty():
				yard_note("%s to %s · ready %s"%[e.Fleet.NAMES[order.hull],a.ports[order.port].name,Ledger.timestamp(g,order.arrival)])
				control(list,"Collect and exchange current hull","collect_import",0,g.clock>=order.arrival and order.port==port)
			for hull in e.Fleet.NAMES.size():
				control(list,e.Fleet.NAMES[hull],"catalog_hull",hull,catalog_hull!=hull)
				if catalog_hull!=hull:continue
				preview(hull,a.ports[source_yard].name if source_yard>=0 else Ledger.Yards.CLASSIC[hull])
				yard_note(specs(e,hull)+" · "+Weight.grams(e.Fleet.SLOTS[hull]*30000.)+" · "+Ledger.RIG[hull])
				if hull==6:yard_note("Service vessel · unavailable for civilian purchase.");continue
				line("Hull price · %d silver"%e.Fleet.PRICES[hull])
				for name in Ledger.Yards.HOME:
					if hull not in Ledger.Yards.stock(name):continue
					var id:=Ledger.yard_index(a,name)
					if id==port:yard_note(name+" · available in local stock");continue
					control(list,"Inspect delivery from "+name,"catalog_yard",id)
				if source_yard>=0:
					var q:=Ledger.offer(g,hull,source_yard)
					if not q.is_empty():
						yard_note("Freight %d silver · total %d silver in advance · ready at %s on %s. At collection your current hull earns 60%% trade-in."%[q.fee,q.total,a.ports[port].name,Ledger.timestamp(g,q.arrival)])
						control(list,"Confirm order · %d silver"%q.total,"order_import",[hull,source_yard],e.money>=q.total and order.is_empty() and e.commission.is_empty())
		elif type=="recovery":
			var quote:=Ledger.rescue(g,false)
			line(quote)
			if quote.begins_with("Move"):control(list,"Confirm local recovery","recover",0)
		elif type=="fishing_guide":
			var catches:Dictionary=e.gear.get("catch_record",{})
			var rows:=preload("res://career/fisheries.gd").guide_rows()
			var completed:=0
			for row in rows:
				if int(catches.get(row.name,0))>0:completed+=1
			line("Species landed · %d / %d"%[completed,rows.size()])
			yard_note("Jamaica is in the Tropical Atlantic. Great Lakes, St. Lawrence and Mississippi are freshwater fisheries.")
			for row in rows:
				var strip:=HBoxContainer.new();list.add_child(strip)
				var pic:=TextureRect.new();pic.texture=g.inventory.meal_icon(row.name,false)
				pic.custom_minimum_size=Vector2(84,42);pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;strip.add_child(pic)
				g.ui.label(strip,("%s · Landed" if int(catches.get(row.name,0))>0 else "%s · Still to catch")%row.name,17,g.ui.INK)
				yard_note(row.regions+"  ·  "+row.tip)
			control(tabs,"Achievements","book_page","awards")
		elif type=="awards":
			control(tabs,"Fishing guide","book_page","fishing_guide")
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
		for item in [["Logbook","log"],["Achievements","awards"],["Fishing guide","fishing_guide"],["Grounding recovery","recovery"]]:control(tabs,item[0],"book_page",item[1])
		clear(list)
		line("Freight aboard · %s   /   Rated payload · %s   /   %d package slots"%[Weight.pounds(e.loaded_freight_lb()),Weight.grams(e.Fleet.SLOTS[e.hull]*30000.),e.Fleet.SLOTS[e.hull]])
		if e.lots.is_empty():line("No freight booked.")
		if e.transit_count()>0:line("%d packages from the old hold will be set on the pier at your next berth." % e.transit_count())
		for lot in e.lots:
			var label:String="%s → %s   ·   %d staged, %d aboard, %d carried, %d delivered"%[lot.good.capitalize(), "Private trade" if lot.private else a.ports[lot.dest].name,lot.staged,lot.aboard,lot.hand,lot.done]
			control(list,label,"choose",lot.id)
			var detail:="Lost %d · Overboard %d · On the pier %d"%[lot.get("lost",0),lot.get("water",0),lot.get("shore",0)]
			if lot.get("bonus",0)>0:
				detail+="   ·   All %d due in %s · %d silver"%[lot.qty,time_left(lot.deadline-e.now),lot.fee] if e.now<=lot.deadline else "   ·   Expired · warehouse delivery still required · 0 silver"
			line(detail)
			if not lot.private:
				if abandon_choice==lot.id:
					line("Close this contract and surrender its remaining packages?")
					control(list,"Confirm abandonment","abandon_confirm",lot.id)
					control(list,"Keep contract","abandon_cancel",0)
				else:control(list,"Abandon contract","abandon_review",lot.id)
	elif type=="yard":
		control(tabs,"Worldwide catalog","book_page","catalog")
		for b in list.get_children():
			if b is Button:
				b.text=b.text.replace("Jamaican coast","sail handling and supplies").replace("Atlantic freight","extra provisions")

func time_left(seconds:float) -> String:
	var minutes:=ceili(maxf(0,seconds)/60.)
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
