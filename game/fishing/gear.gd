extends RefCounted
const D=preload("res://fishing/tackle_data.json")
const TYPES=["Float","Bottom","Active lure","Trolling"]
const LEADS=["FloatLeader","BottomLeader","CastLeader","TrollLeader"]
const LOAD=[2.,5.,9.,15.]
const ROD_M=[2.085415,2.544001,2.314708,2.863015]
const GAUGE=[.22,.34,.49]
const FT=1./.3048
const TEST=[2.,5.,12.]
const BAIT="ShrimpPieces"
const Fishery=preload("res://career/fisheries.gd")
static var pictures:Dictionary={}
static var loaded:=false

static func mount()->bool:
	if loaded:return true
	var path:=OS.get_environment("PRA_GEAR_PACK")
	if path.is_empty():path=OS.get_executable_path().get_base_dir().path_join("MarineGear.zip")
	if not FileAccess.file_exists("res://MarineGear/LightPole.glb.import") and not ProjectSettings.load_resource_pack(path,false):
		push_error("Missing MarineGear.zip. Extract the complete game folder.")
		return false
	if FileAccess.file_exists("res://MarineGear/uids.json"):
		var refs:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://MarineGear/uids.json"))
		for key in refs:
			var uid:=ResourceUID.text_to_id(key)
			if not ResourceUID.has_id(uid):ResourceUID.add_id(uid,refs[key])
	loaded=true
	return true

static func icon(id:String,cooked:=false,large:=false)->Texture2D:
	if not mount():return null
	var folder:="Grilled" if cooked else "Fish"
	var root:="res://MarineGear/Icons/"
	var path:=root+folder+"/"+id+".png"
	if not FileAccess.file_exists(path):path=root+"Equipment/"+id+".png"
	var key:=path+str(large)
	if pictures.has(key):return pictures[key]
	var img:=Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path))!=OK:return null
	if not large and img.get_width()>192:
		img.resize(192,maxi(1,roundi(192.*img.get_height()/img.get_width())),Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	if pictures.size()>=52:pictures.erase(pictures.keys()[0])
	pictures[key]=ImageTexture.create_from_image(img)
	return pictures[key]

static func setup(id:String,starter:=false)->Dictionary:
	return {"rod":id,"starter":starter,"method":0,"line":"FineLineSpool" if starter else "",
		"hook":"SmallHook" if starter else "","float":"CorkButton" if starter else "",
		"sinker":"","leader":"FloatLeader" if starter else "","swivel":"BarrelSwivel" if starter else "",
		"bait":BAIT,"holder":-1,"drag":.48,"speed":2,"depth":1.5,"cast":{}}

static func inventory(e)->Dictionary:
	if not e.gear.has("angler"):
		e.gear.angler={"version":2,"rods":[],"owned":{},"mounts":[],"selected":-1,"mode":false}
		if e.gear.pole or e.packages.values().any(func(b):return int(b.get("contents",{}).get("pole",0))>0):
			var old:=setup("LightPole",true)
			old.cast=e.rod
			e.gear.angler.rods.append(old)
			if e.gear.pole_out or not old.cast.is_empty():e.gear.angler.selected=0;e.gear.angler.mode=true
	return e.gear.angler

static func bait_key(id:String)->String:
	return "bait" if id==BAIT else "bait/"+id

static func count(e,id:String)->int:
	if D.data.stock.get(id,{}).get("group","")=="Bait":return int(e.gear.get(bait_key(id),0))
	return int(inventory(e).owned.get(id,0))

static func adjust(e,id:String,n:int):
	if D.data.stock.get(id,{}).get("group","")=="Bait":e.gear[bait_key(id)]=count(e,id)+n
	elif not id.is_empty():inventory(e).owned[id]=count(e,id)+n

static func rank(id:String)->int:
	return int(D.data.stock.get(id,{}).get("rank",0))

static func fields(s:Dictionary)->Array:
	var keys:=["line","hook","swivel","leader","bait"]
	if s.method==0:keys.insert(2,"float")
	if s.method==1:keys.insert(2,"sinker")
	return keys

# Shared by the pre-cast check, the tackle picker and shop descriptions.
static func accepts_method(id:String,method:int)->bool:
	if D.data.stock[id].group=="Lures":return method==3 or (method==2 and id!="TrollingFeather")
	return method<2 or (method==3 and rank(id)>=10)

static func reason(s:Dictionary,k:String,id:String)->String:
	match k:
		"leader":
			if id!=LEADS[s.method]:return "Fit the "+D.data.stock[LEADS[s.method]].name+"."
		"line":
			if rank(id)>rank(s.rod):return "Line exceeds the rod’s working load."
		"hook":
			if rank(id)>rank(s.rod)+1:return "That hook needs a heavier rod."
		"sinker":
			if rank(id)>rank(s.rod)+1:return "Use a lighter sinker."
		"swivel":
			if id!="BarrelSwivel" and not s.method in {"SplitRing":[2,3],"SnapLink":[0,2],"ThreeWay":[1]}[id]:return "Change the connector for this method."
		"bait":
			if not accepts_method(id,s.method):
				if s.method==3:return "Choose trolling bait or a lure."
				if s.method<2:return "Choose natural bait."
				return "Trolling only." if id=="TrollingFeather" else "Active fishing needs a lure."
	return ""

static func problem(s:Dictionary,e=null)->String:
	for k in fields(s):
		if s[k]=="":return "Fit a "+k+" first."
		var issue:=reason(s,k,s[k])
		if issue!="":return issue
	if e!=null and not fitted("bait",s.bait) and count(e,s.bait)<1 and s.cast.is_empty():return "Restock "+D.data.stock[s.bait].name+"."
	return ""

static func detail(id:String)->String:
	var spec:Dictionary=D.data.stock[id]
	match spec.group:
		"Bait":return "Float, bottom & trolling" if accepts_method(id,3) else "Float & bottom"
		"Rod & reel":return "%.1f ft   ·   %d kg"%[ROD_M[rank(id)-1]*FT,LOAD[rank(id)-1]]
		"Line":return "%s   ·   %.2f mm"%[spec.spec,GAUGE[rank(id)-1]]
		"Sinkers":return "%s   ·   %d ft reach"%[spec.spec,roundi([0,6,14,45,130,360][rank(id)]*FT)]
		"Lures":return "Trolling only" if id=="TrollingFeather" else spec.spec+"   ·   Reusable"
	return spec.spec

static func targets(id:String,e,port:int)->String:
	var idx:int=D.data.baits.find(id)
	if idx<0:return ""
	var local:=Fishery.local_species(e.atlas.ports[port])
	var near:=PackedStringArray()
	var other:=PackedStringArray()
	for name in D.data.species:
		if D.data.species[name].preferences[idx]!=2:continue
		if local.has(name):near.append(name)
		else:other.append(name)
	near.append_array(other)
	if near.is_empty():
		for name in D.data.species:
			if D.data.species[name].preferences[idx]>0:near.append(name)
	return ", ".join(near.slice(0,3))

static func fitted(k:String,id:String)->bool:
	return k!="bait" or D.data.stock.get(id,{}).get("group","")=="Lures"

static func fit(e,s:Dictionary,k:String,id:String)->bool:
	if s.holder>=0 or not s.cast.is_empty() or not k in fields(s) or count(e,id)<1:return false
	var group:String=D.data.stock[id].group
	if not group in {"bait":["Bait","Lures"],"line":["Line"],"float":["Floats"],"sinker":["Sinkers"],"leader":["Leaders"],"hook":["Hooks"],"swivel":["Swivels"]}[k]:return false
	if fitted(k,s[k]):adjust(e,s[k],1)
	if fitted(k,id):adjust(e,id,-1)
	s[k]=id
	return true

static func change(e,s:Dictionary,method:int):
	if s.holder>=0 or not s.cast.is_empty() or method==s.method:return
	for k in ["leader","sinker","float"]:
		adjust(e,s[k],1);s[k]=""
	s.method=method
	if count(e,LEADS[method])>0:fit(e,s,"leader",LEADS[method])

static func available(e,port:int,id:String)->bool:
	var loc:Dictionary=e.atlas.ports[port]
	var zone:=Fishery.region(loc.get("lat",0.),loc.get("lon",0.))
	if D.data.stock[id].group!="Bait":return true
	var fresh:=zone in ["Mississippi","St. Lawrence","Great Lakes"]
	if fresh:return rank(id)<=7 or id==BAIT
	if rank(id)<8:return id in ["BreadDough","SalmonRoe"] and (id=="BreadDough" or zone=="North Pacific")
	if id in ["FlyingFish","Ballyhoo"]:return absf(loc.get("lat",0.))<33.
	return true

const SIZES=["Small","Medium","Bulk"]

# Only package quantities enter the merchant calculation. Inventory holds individual units.
static func quote(e,port:int,id:String,n:int,tier:=0)->Dictionary:
	if port<0 or port>=e.atlas.ports.size() or n<1 or n>64 or not D.data.stock.has(id) or not available(e,port,id):return {}
	var item:Dictionary=D.data.stock[id]
	var units:=1
	var base:int
	if item.group=="Bait":
		if tier<0 or tier>=item.packages.size():return {}
		var pack:Dictionary=item.packages[tier]
		units=int(pack.units)
		base=int(pack.price)
	else:
		if tier!=0:return {}
		base=int(item.price)
	var price:int=e.merchant_price(base,port,true)
	return {"units":units,"price":price,"cost":price*n,"total":units*n}

static func purchase(e,port:int,id:String,n:int,tier:=0)->String:
	var bill:=quote(e,port,id,n,tier)
	if bill.is_empty():return "Unavailable here."
	var item:Dictionary=D.data.stock[id]
	if e.money<bill.cost:return "Insufficient silver."
	var bag:=inventory(e)
	if item.group=="Rod & reel":
		if bag.rods.size()+n>5:return "Five setups maximum, including mounted rods."
		for i in n:bag.rods.append(setup(id))
	else:
		if item.group=="Bait" and not e.inventory_slots.accepts(e,{bait_key(id):bill.total}):return "Make room in your inventory for all %d portions."%bill.total
		adjust(e,id,bill.total)
	e.money-=bill.cost
	e.career.add("provision_spent",bill.cost)
	if item.group=="Bait":
		return "%d × %s   ·   %d %s   ·   %d silver"%[n,SIZES[tier],bill.total,item.name.to_lower(),bill.cost]
	return "Bought %d × %s for %d silver."%[n,item.name,bill.cost]
