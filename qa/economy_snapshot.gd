extends SceneTree
const Fleet=preload("res://fleet.gd")
const Sails=preload("res://sail_response.gd")
const Shop=preload("res://provisions.gd")
const Pantry=preload("res://galley/pantry.gd")
const Fish=preload("res://fishing/catalog.gd")
func _initialize():call_deferred("run")
func table(folder:String,name:String,columns:Array)->FileAccess:
	var file:=FileAccess.open(folder.path_join(name+".csv"),FileAccess.WRITE)
	file.store_csv_line(PackedStringArray(columns))
	return file
func row(file:FileAccess,values:Array):
	var cells:=PackedStringArray()
	for value in values:cells.append(str(value))
	file.store_csv_line(cells)
func run():
	var out:=OS.get_environment("ECONOMY_REVIEW")
	if out.is_empty() or DirAccess.make_dir_recursive_absolute(out)!=OK:quit(1);return
	var a=load("res://atlas.gd").new();a.setup()
	var e=load("res://freight_book.gd").new();e.initialize(a);e.dice.seed=16911207
	var hulls=table(out,"Hulls",["Ship","Purchase silver","Package slots","Reference load kg","Empty target kn","Rated load target kn"])
	for k in Fleet.KINDS.size():
		var speeds:=[]
		for fill in [0.,1.]:
			var v:=Sails.target(Fleet.LENGTH[k],10./1.94384,Sails.drive(k==0,PI/2,PI/2),1.,1.,fill)
			speeds.append(snappedf(v*1.94384*float([1.,1.,1.,1.,.93,.96,1.085][k]),.01))
		row(hulls,[Fleet.NAMES[k],Fleet.PRICES[k] if k!=6 else "Unavailable",Fleet.SLOTS[k],Fleet.SLOTS[k]*30,speeds[0],speeds[1]])
	var items=table(out,"Outfitting",["Item","Silver each"])
	for key in Shop.STOCK:row(items,[Shop.STOCK[key][0],float(Shop.STOCK[key][1])*.5])
	for key in Pantry.MARKETS:row(items,[key,Pantry.MARKETS[key]])
	row(items,["Coastal sloop refit",60])
	var fish=table(out,"Fish",["Fish","Record type","Raw silver","Grilled silver"])
	for group in [Fish.SPECIES,Fish.LEGACY]:
		for key in group:
			row(fish,[key,"Current" if key in Fish.SPECIES else "Legacy save",Fish.price(key),Fish.price(key)+Pantry.PREMIUM])
	var freight=table(out,"Posted-freight",["Origin","Destination","Cargo","Packages","lb each","On-time payout silver","Late payout silver","Route NM","Hours at 6 kn","Gross silver per sailing hour at 6 kn"])
	var prices=table(out,"Port-markets",["Port","Good","Initial units","Buy silver","Sell silver","Demand units"])
	var offers:=0
	for id in a.ports.size():
		e.make_board(id)
		for bid in e.board:
			var hours:float=a.length_between(id,bid.dest)/1852./6.
			row(freight,[a.ports[id].name,a.ports[bid.dest].name,bid.good,bid.qty,bid.lb,bid.fee,0 if bid.bonus>0 else bid.fee,snappedf(hours*6.,.01),snappedf(hours,.001),snappedf(bid.fee/maxf(.0001,hours),.01)])
			offers+=1
		for key in e.stocks[id]:
			row(prices,[a.ports[id].name,key,e.stocks[id][key],e.price(id,key,true),e.price(id,key,false),e.need(id,key)])
	for file in [hulls,items,fish,freight,prices]:file.close()
	print("ECONOMY ",a.ports.size()," ports, ",offers," signed-price examples")
	quit(int(offers==0))
