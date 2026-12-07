extends "res://desk.gd"
const Weight = preload("res://ui/weight.gd")
const Marks=preload("res://package_marks.gd")
const Market=preload("res://provisions.gd")
var selling:=false
var quantities:={}
var footer:HBoxContainer
var bill:Label
var check:Button
var confirm_offer:=-1

func display(type:String,port:int,e,a):
	if is_instance_valid(footer):layout.remove_child(footer);footer.queue_free();footer=null;bill=null;check=null
	super.display(type,port,e,a)
	var office:bool=type=="clerk" and clerk_tab=="Freight"
	portrait.visible=not office and type not in ["manifest","yard"]
	frame.offset_left=-555 if office or type=="manifest" else -424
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
				line(detail)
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
	elif type=="manifest":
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
	elif type=="yard":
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
