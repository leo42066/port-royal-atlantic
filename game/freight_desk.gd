extends "res://desk.gd"
const Marks=preload("res://package_marks.gd")
var confirm_offer:=-1

func display(type:String,port:int,e,a):
	super.display(type,port,e,a)
	var office:bool=type=="clerk" and clerk_tab=="Freight"
	portrait.visible=not office and type!="manifest"
	frame.offset_left=-555 if office or type=="manifest" else -424
	frame.offset_right=-frame.offset_left
	frame.offset_top=-324 if office else -271
	frame.offset_bottom=-frame.offset_top
	balance.text="%d silver · %d packages aboard" % [e.money,e.aboard()]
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
				var b:Button=control(list,"%s  →  %s   ·   %s   ·   %d lb   ·   %d silver%s"%[o.good.capitalize(),a.ports[o.dest].name,tag,o.qty*o.lb,o.fee,urgent],"review_offer",o.id)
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
				b.tooltip_text="%d crates, %d barrels · %d lb each · %d silver per package"%[marks.crates,marks.barrels,o.lb,o.rate+o.bonus]
		if e.board.is_empty(): line("All freight on this board has been booked.")
	elif type=="shop":
		var b:Button=control(list,"Fishing pole    ·    12 silver","gear","pole",not e.gear.pole and e.money>=12)
		list.move_child(b,2)
		b=control(list,"Bait    ·    4 pieces    ·    2 silver","gear","bait",e.money>=2)
		list.move_child(b,3)
		b=control(list,"Spare candle    ·    1 silver","gear","candles",e.money>=1)
		list.move_child(b,4)
		b=control(list,"Ship lantern with candle    ·    %d silver"%e.LANTERN_PRICE,"gear","lantern",e.money>=e.LANTERN_PRICE)
		list.move_child(b,5)
		for kind in e.pantry.MARKETS:
			control(list,"Raw %s   ·   %d silver"%[kind.to_lower(),e.pantry.MARKETS[kind]],"raw_food",kind,e.money>=e.pantry.MARKETS[kind])
		var stacks:Dictionary={}
		for item in e.pantry.bag.values():
			if not e.pantry.fish(item):continue
			var title:String=e.pantry.title(item)
			if not stacks.has(title):stacks[title]=[item,0]
			stacks[title][1]+=1
		for title in stacks:
			var item:Dictionary=stacks[title][0]
			control(list,"Sell %s   ·   %d available   ·   %d silver each"%[title,stacks[title][1],e.pantry.price(item)],"sell_fish",item.id)
	elif type=="manifest":
		clear(list)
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
