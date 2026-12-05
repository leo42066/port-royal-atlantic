extends RefCounted
const Fleet=preload("res://fleet.gd")
var atlas
var stocks:Array=[]
var seen:Dictionary={}
var inbound:Dictionary={}
var lots:Array=[]
var board:Array=[]
var board_port=-1
var visits=0
var serial=0
var money=40
var hull=0
var commission:Dictionary={}
var coastal=false
var ocean_fit=false
var food=2
var water=4
var hunger=92.
var thirst=92.
var chosen=-1
var last_market=0.
func initialize(a):
	atlas=a;stocks=[]
	for p in a.ports:
		var store={}
		for g in p.market:store[g]=int(p.market[g][1])
		stocks.append(store)
func tier()->int:
	if hull>=3 or hull==2 and ocean_fit:return 3
	if hull==2:return 2
	return 1 if coastal and hull==0 else 0
func occupied()->int:
	var n=0
	for l in lots:n+=int(l.aboard)+int(l.staged)+int(l.hand)
	return n
func aboard()->int:
	var n=0
	for l in lots:n+=int(l.aboard)
	return n
func carrying()->int:
	for l in lots:
		if l.hand:return l.id
	return -1
func job(id:int):
	for l in lots:
		if l.id==id:return l
	return null
func target(id:int,g:String)->int:return int(atlas.ports[id].market[g][2]) if atlas.ports[id].market.has(g) else 0
func need(id:int,g:String)->int:
	var pending=int(inbound.get(str(id)+"/"+g,0))
	for l in lots:
		if l.dest==id and l.good==g and not l.private and not l.service:pending+=int(l.qty)-int(l.done)
	return maxi(0,target(id,g)-int(stocks[id].get(g,0))-pending)
func price(id:int,g:String,buy:bool)->int:
	return price_for_stock(id,g,buy,stocks[id].get(g,0))
func price_for_stock(id:int,g:String,buy:bool,stock:int)->int:
	var base=float(atlas.goods[g][1]);var q=float(stock);var t=maxi(1,target(id,g))
	var fraction=(q if buy else q+1.)/t
	var factor=1.55 if fraction<=.5 else 1.23 if fraction<=1. else 1. if fraction<=1.25 else .78
	return maxi(1,ceili(base*factor*1.04) if buy else floori(base*factor*.96))
func candidates(id:int)->Array:
	var ds=[]
	for other in atlas.ports.size():
		if other!=id:ds.append(other)
	ds.sort_custom(func(a,b):return atlas.length_between(id,a)<atlas.length_between(id,b))
	var ans=[ds[0]]
	for other in ds.slice(1):
		var d=atlas.length_between(id,other)
		if tier()==3 or tier()==2 and d<=36000 or tier()==1 and d<=17000:ans.append(other)
	return ans
func freight_rate(id:int,to:int,q:int,g:String,service:bool)->int:
	var sailing=atlas.length_between(id,to)/3.0867/60.
	var shortage=0. if service else clampf(float(need(to,g))/maxi(1,target(to,g)),0,1)
	return maxi(2,roundi(q*.125*(6.+sailing)*(1.+.40*shortage)*(1.+.15*clampf((sailing-24.)/90.,0,1))))
func remember(id:int,t:float):
	var bids=[]
	for g in stocks[id]:
		if need(id,g)>0:bids.append([g,price(id,g,false),need(id,g)])
	bids.sort_custom(func(a,b):return a[2]>b[2])
	seen[id]={"t":t,"bids":bids}
func make_board(id:int):
	if board_port==id:return
	board_port=id;board=[];visits+=1
	var ds=candidates(id);var sizes=[1,2,4,6,12]
	if tier()==2:sizes=[2,6,12,20,32]
	if tier()==3:sizes=[2,8,16,mini(32,Fleet.SLOTS[hull]),maxi(36,roundi(Fleet.SLOTS[hull]*.8))]
	var used_out={};var used_in={}
	for j in 5:
		var to:int=ds[0] if j==0 else int(ds[(visits+j*2)%ds.size()])
		if ds.size()>1 and j==4:to=ds[-1]
		var wanted:int=mini(sizes[j],Fleet.SLOTS[hull]);var good="";var qty=wanted
		var opts=stocks[id].keys();opts.sort()
		for off in opts.size():
			var item=opts[(off+visits*3+j*5)%opts.size()]
			var free=int(stocks[id][item])-int(used_out.get(item,0))
			var left=need(to,item)-int(used_in.get(str(to)+item,0))
			if mini(free,left)>=wanted:
				good=item;break
		var service=good==""
		if service:
			good=["Sealed dispatch","Cooper’s empties","Shipyard tools","Sailmaker’s canvas","Ship’s stores"][j]
		else:
			used_out[good]=int(used_out.get(good,0))+qty;used_in[str(to)+good]=int(used_in.get(str(to)+good,0))+qty
		serial+=1
		board.append({"id":serial,"origin":id,"dest":to,"good":good,"qty":qty,"fee":freight_rate(id,to,qty,good,service),"service":service})
func accept(index:int)->String:
	if index<0 or index>=board.size():return "Select an available order."
	var o=board[index]
	if occupied()+int(o.qty)>Fleet.SLOTS[hull]:return "This booking needs %d free slots."%o.qty
	if not o.service:
		if int(stocks[o.origin][o.good])<int(o.qty) or need(o.dest,o.good)<int(o.qty):return "This order has filled. Choose another shipment."
		stocks[o.origin][o.good]-=int(o.qty)
	var l=o.duplicate(true);l.merge({"staged":o.qty,"aboard":0,"hand":0,"done":0,"private":false})
	lots.append(l);chosen=int(l.id);board.remove_at(index)
	return "Signed. Collect %d packages inside Receiving A."%o.qty
func buy(id:int,g:String)->String:
	if occupied()>=Fleet.SLOTS[hull]:return "Your hold is fully booked."
	if int(stocks[id].get(g,0))<=0:return "The merchant has sold this lot."
	var cost=price(id,g,true)
	if money<cost:return "You need %d silver."%cost
	money-=cost;stocks[id][g]-=1
	for l in lots:
		if l.private and l.origin==id and l.good==g:l.qty+=1;l.staged+=1;chosen=l.id;return "Bought one package. Collect it at Receiving A."
	serial+=1;chosen=serial
	lots.append({"id":serial,"origin":id,"dest":-1,"good":g,"qty":1,"fee":0,"service":false,"staged":1,"aboard":0,"hand":0,"done":0,"private":true})
	return "Bought one package. Collect it at Receiving A."
func handle(id:int,at_warehouse:bool,amount:int)->String:
	var hand=job(carrying())
	if hand!=null:
		if not at_warehouse:
			hand.aboard+=int(hand.hand);hand.hand=0;return "Cargo stowed aboard."
		if id==int(hand.origin):
			hand.staged+=int(hand.hand);hand.hand=0;return "Cargo returned to its warehouse bay."
		if not hand.private and hand.dest!=id:return "This shipment is marked for "+str(atlas.ports[hand.dest].name)+"."
		var qty=int(hand.hand)
		if hand.private:
			qty=mini(qty,need(id,hand.good))
			if qty==0:return "No open bid here. Return the goods aboard."
			var paid=0
			for n in qty:paid+=price(id,hand.good,false);stocks[id][hand.good]=int(stocks[id].get(hand.good,0))+1
			money+=paid;hand.hand-=qty;hand.done+=qty
			if hand.done==hand.qty:lots.erase(hand)
			return "Sold %d packages for %d silver."%[qty,paid]
		hand.hand=0;hand.done+=qty
		if not hand.service:stocks[id][hand.good]=int(stocks[id].get(hand.good,0))+qty
		if hand.done==hand.qty:
			money+=int(hand.fee);lots.erase(hand);return "Freight delivered. Earned %d silver."%hand.fee
		return "Delivered %d of %d packages."%[hand.done,hand.qty]
	var choices=lots.duplicate()
	choices.sort_custom(func(a,b):return int(a.id==chosen)>int(b.id==chosen))
	for l in choices:
		if at_warehouse and (l.origin!=id or l.staged==0):continue
		if not at_warehouse and (l.aboard==0 or (l.dest!=id and not l.private)):continue
		var n=mini(amount,int(l.staged if at_warehouse else l.aboard))
		if at_warehouse:l.staged-=n
		else:l.aboard-=n
		l.hand=n;chosen=l.id;return "%s × %d   •   %s"%[l.good,n,"Carry to the ship" if at_warehouse else "Take to Receiving A"]
	return "No matching cargo here. Check your manifest."
func provision(pack:bool)->String:
	var cost=2 if pack else 1
	if money<cost:return "You need %d silver."%cost
	money-=cost
	if pack:food+=1
	else:water+=2
	return "Provisions stowed."
func consume(meal:bool)->String:
	if meal:
		if food<=0:return "Out of rations."
		if hunger>=99:return "Already well fed."
		food-=1;hunger=minf(100,hunger+39);return "Ate a ration."
	if water<=0:return "Out of drinking water."
	if thirst>=99:return "Already hydrated."
	water-=1;thirst=minf(100,thirst+37);return "Drank from the flask."
func exchange(id:int)->String:
	if not commission.is_empty():return "Return the service ship before trading hulls."
	if id==hull or id<0 or id>=6:return "Choose a different hull."
	if occupied()>Fleet.SLOTS[id]:return "Deliver outstanding cargo before taking a smaller hold."
	var net=int(Fleet.PRICES[id])-floori(float(Fleet.PRICES[hull])*.60)
	if net>money:return "The shipyard needs %d more silver."%(net-money)
	money-=net;hull=id;coastal=false;ocean_fit=false;board_port=-1;return "Papers signed. Your new ship is at the berth."
func service(port:int)->String:
	if port not in [0,1,2,6,11,12,13,14,15] and atlas.ports[port].name!="London":return "Call at an English shipping yard."
	if commission.is_empty():
		if tier()<3:return "The escort assignment requires an ocean-ready ship."
		if occupied()>Fleet.SLOTS[6]:return "Clear freight until 64 slots will hold your bookings."
		commission={"hull":hull,"coastal":coastal,"ocean_fit":ocean_fit};hull=6;coastal=false;ocean_fit=false
		board_port=-1;return "Service papers signed. Your merchant vessel is held for your return."
	if occupied()>Fleet.SLOTS[int(commission.hull)]:return "Clear enough cargo for your merchant ship."
	hull=commission.hull;coastal=commission.coastal;ocean_fit=commission.ocean_fit;commission={};board_port=-1
	return "Escort returned to the navy. Your merchant ship is ready."
func refit()->String:
	var cost=60 if hull==0 else 300
	if hull not in [0,2] or (hull==0 and coastal) or (hull==2 and ocean_fit):return "This ship has no outstanding range refit."
	if money<cost:return "The refit costs %d silver."%cost
	money-=cost
	if hull==0:coastal=true;water+=4
	else:ocean_fit=true;water+=8
	board_port=-1;return "Refit complete. The clerk can offer longer routes."
func advance(t:float):
	if t-last_market<240:return
	last_market=t
	for i in stocks.size():
		for g in stocks[i]:
			var spec=atlas.ports[i].market[g];var v=int(stocks[i][g]);var tgt=int(spec[2])
			if spec[0]=="Export":stocks[i][g]=mini(tgt*3,v+2)
			elif spec[0]=="Import":stocks[i][g]=maxi(0,v-1)
var builder:=""
const FIELDS=["builder","commission","seen","inbound","stocks","lots","board","board_port","visits","serial","money","hull","coastal","ocean_fit","food","water","hunger","thirst","chosen","last_market"]
func state()->Dictionary:
	var d={}
	for k in FIELDS:d[k]=get(k)
	return d.duplicate(true)
func restore(d:Dictionary):
	var defaults=stocks.duplicate(true)
	for k in FIELDS:
		if d.has(k):set(k,d[k])
	while stocks.size()<defaults.size():stocks.append(defaults[stocks.size()])
