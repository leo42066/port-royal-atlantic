extends RefCounted

const PERSONAL := 10
const HOTBAR := 9
const CHEST := 27
const STACK := 64
const SUPPLIES := ["food","water","bait","candles","charcoal","hook","pole","coat","mallet"]
const TOOLS := ["hook","pole","coat","mallet"]
static var supplies:Array=SUPPLIES.duplicate()
static func _static_init():
	for id in preload("res://fishing/tackle_data.json").data.baits.slice(0,18):
		if id!="ShrimpPieces":supplies.append("bait/"+id)
var personal:Array = []
var recovery_port := 0
var recovery_count := 0

static func meal_key(item:Dictionary)->String:
	return ("grill/" if item.cooked else "raw/")+str(item.species)

static func limit(key:String)->int:
	return 1 if key in TOOLS or key.begins_with("lamp/") or key=="lantern" else STACK

static func meals(e,box:Dictionary)->Dictionary:
	if box.is_empty():return e.pantry.bag
	return box.contents.get_or_add("meals",{})

static func amount(e,box:Dictionary,key:String)->int:
	if not box.is_empty():return int(box.contents.get(key,0))
	return int(e.get(key) if key in ["food","water"] else e.gear.get(key,0))

static func adjust(e,box:Dictionary,key:String,n:int):
	var total:=amount(e,box,key)+n
	if not box.is_empty():box.contents[key]=total
	elif key in ["food","water"]:e.set(key,total)
	else:e.gear[key]=total

static func put(grid:Array,key:String,count:int,ids:Array=[])->int:
	var left:=count
	for empty in [false,true]:
		for i in grid.size():
			if left<=0:return count
			var s:Dictionary=grid[i]
			if empty!=s.is_empty() or s.get("key",key)!=key:continue
			var n:=mini(left,limit(key)-int(s.get("n",0)))
			if n<=0:continue
			s.key=key;s.n=int(s.get("n",0))+n
			if not ids.is_empty():s.get_or_add("ids",[]).append_array(ids.slice(count-left,count-left+n))
			left-=n
	return count-left

func grid(e,box:Dictionary={})->Array:
	var rows:Array=personal if box.is_empty() else box.get_or_add("slots",[])
	var size:=PERSONAL+HOTBAR if box.is_empty() else CHEST
	var first:=rows.is_empty() and box.is_empty()
	rows.resize(size)
	if first:
		for j in 2:
			var k:String=["food","water"][j]
			if amount(e,box,k)>0:rows[PERSONAL+j]={"key":k,"n":mini(STACK,amount(e,box,k))}
	var counts:={}
	var ids:={}
	for k:String in supplies:counts[k]=amount(e,box,k)
	var loc:String=box.get("uid","")
	for i in e.gear.get("lamps",[]).size():
		var lamp:Dictionary=e.gear.lamps[i]
		if (loc=="" and lamp.hull==-1 and not lamp.has("chest")) or (loc!="" and lamp.get("chest","")==loc):
			counts["lamp/"+str(i)]=1
	for id in meals(e,box):
		var key:=meal_key(meals(e,box)[id])
		ids.get_or_add(key,{} )[id]=true
	for i in size:
		var slot:Dictionary=rows[i] if rows[i] is Dictionary else {}
		rows[i]=slot
		if slot.is_empty():continue
		var key:String=slot.key
		if slot.has("ids"):
			var keep:=[]
			var available:Dictionary=ids.get(key,{})
			for id in slot.ids:
				if keep.size()<STACK and available.erase(id):keep.append(id)
			slot.ids=keep;slot.n=keep.size()
		else:
			slot.n=mini(mini(int(slot.n),limit(key)),int(counts.get(key,0)))
			counts[key]=int(counts.get(key,0))-slot.n
		if slot.n<=0:slot.clear()
	for key in counts:
		if counts[key]>0:put(rows,key,counts[key])
	for key in ids:
		var remaining:Array=ids[key].keys()
		if not remaining.is_empty():put(rows,key,remaining.size(),remaining)
	return rows

func accepts(e,order:Dictionary)->bool:
	var preview:=grid(e).duplicate(true)
	for key in order:
		if put(preview,key,order[key])!=order[key]:return false
	return true

func relocate(e,source:Dictionary,dest:Dictionary,key:String,n:int,ids:Array):
	if is_same(source,dest) or (source.is_empty() and dest.is_empty()):return
	if key.begins_with("lamp/"):
		var lamp:Dictionary=e.gear.lamps[int(key.get_slice("/",1))]
		if dest.is_empty():lamp.erase("chest");lamp.hull=-1
		else:lamp.chest=dest.uid;lamp.hull=-2;lamp.lit=false
	elif not ids.is_empty():
		var src:=meals(e,source);var dst:=meals(e,dest)
		for id in ids:dst[id]=src[id];src.erase(id)
	else:
		adjust(e,source,key,-n);adjust(e,dest,key,n)
		if key=="coat" and not e.gear.get("coat",0):e.gear.coat_worn=false

func transfer(e,source:Dictionary,from:int,dest:Dictionary,to:int,n:int)->bool:
	var a:=grid(e,source);var b:=grid(e,dest)
	if from<0 or from>=a.size() or to<0 or to>=b.size() or n<=0 or (is_same(a,b) and from==to):return false
	var s:Dictionary=a[from];var t:Dictionary=b[to]
	if s.is_empty() or n>int(s.n):return false
	var key:String=s.key
	if key=="pole" and not is_same(a,b) and e.gear.has("angler"):
		for rod in e.gear.angler.rods:
			if rod.starter and (rod.holder>=0 or not rod.cast.is_empty()):return false
	if t.get("key",key)!=key or int(t.get("n",0))+n>limit(key):return false
	var moved:Array=s.get("ids",[]).slice(0,n)
	relocate(e,source,dest,key,n,moved)
	t.key=key;t.n=int(t.get("n",0))+n
	if s.has("ids"):
		t.get_or_add("ids",[]).append_array(moved)
		s.ids=s.ids.slice(n)
	s.n-=n
	if s.n==0:s.clear()
	e.pantry.revision+=1
	return true

func recovery_chest(e)->Dictionary:
	e.serial+=1
	var uid:="recovery-"+str(e.serial)
	while e.packages.has(uid):
		e.serial+=1;uid="recovery-"+str(e.serial)
	var b={"uid":uid,"lot":-1,"serial":e.serial,"equipment":"chest","port":recovery_port,"where":"pickup","kind":"Chest","lb":32,"contents":{},"recovered_inventory":true}
	e.packages[uid]=b;recovery_count+=1
	return b

# Preserve any excess in real pickup chests. The operation never discards a record.
func overflow(e,source:Dictionary={}):
	var rows:=grid(e,source);var used:={};var assigned:={}
	for s in rows:
		if s.is_empty():continue
		used[s.key]=used.get(s.key,0)+int(s.n)
		for id in s.get("ids",[]):assigned[id]=true
	var pending:={}
	for k:String in supplies:
		var extra:=amount(e,source,k)-int(used.get(k,0))
		if extra>0:pending[k]={"n":extra,"ids":[]}
	for i in e.gear.get("lamps",[]).size():
		var lamp:Dictionary=e.gear.lamps[i];var k:="lamp/"+str(i)
		var here:bool=lamp.hull==-1 and not lamp.has("chest") if source.is_empty() else lamp.get("chest","")==source.uid
		if here and not used.has(k):pending[k]={"n":1,"ids":[]}
	for id in meals(e,source):
		if assigned.has(id):continue
		var k:=meal_key(meals(e,source)[id]);var entry:Dictionary=pending.get_or_add(k,{"n":0,"ids":[]})
		entry.n+=1;entry.ids.append(id)
	var chest:Dictionary={}
	for k in pending:
		var row:Dictionary=pending[k]
		while row.n>0:
			if chest.is_empty():chest=recovery_chest(e)
			var moved:=put(grid(e,chest),k,row.n,row.ids)
			if moved:
				relocate(e,source,chest,k,moved,row.ids.slice(0,moved))
				row.ids=row.ids.slice(moved);row.n-=moved
			if row.n>0:chest={}
	grid(e,source)

func migrate(e,legacy:Dictionary):
	var containers:Array=[e.pantry.bag,legacy.get("locker",{})]
	var salt:=int(e.gear.get("salt",0));e.gear.erase("salt")
	for b in e.packages.values():
		if b.get("equipment","")=="salter":
			b.equipment="chest";b.kind="Chest";b.lb=32;b.contents={"meals":b.get("cured",{})}
			b.erase("cured");b.erase("uses")
		if b.get("equipment","")=="chest":
			var contents:Dictionary=b.get_or_add("contents",{})
			salt+=int(contents.get("salt",0));contents.erase("salt")
			containers.append(contents.get("meals",{}))
	for grate in e.pantry.grates:
		for list in [grate.input,grate.output]:
			for item in list:clean_meal(item)
	for container in containers:
		for item in container.values():clean_meal(item)
	e.money+=salt
	for id in legacy.get("locker",{}):
		e.pantry.bag[id]=legacy.locker[id]
	for b in e.packages.values():
		if b.get("equipment","")=="chest":overflow(e,b)
	overflow(e)

static func clean_meal(item:Dictionary):
	if item.get("salted",false):item.cooked=false
	item.erase("salted");item.erase("fresh_since")
