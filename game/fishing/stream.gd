extends RefCounted
# Hold only the selected tackle and catches on live lines. Godot loads the
# shared texture set once on a worker, before the first LOD is needed.
var ready:={}
var pending:={}
var wanted:={}

static func path(id:String,tier:int)->String:
	return "res://MarineGear/"+id+("" if tier==0 else "_LOD"+str(tier))+".glb"

func request(id:String,tier:int):
	var p:=path(id,tier)
	wanted[p]=true
	if ready.has(p) or pending.has(p):return
	if ResourceLoader.has_cached(p):
		ready[p]=load(p)
	elif ResourceLoader.load_threaded_request(p,"PackedScene")==OK:
		pending[p]=true

func plan(bag:Dictionary):
	wanted.clear()
	for s in bag.rods:
		if s.cast.has("species"):
			var fish:Dictionary=preload("res://fishing/tackle_data.json").data.species.get(s.cast.species,{})
			if not fish.is_empty():
				for tier in 3:request(fish.id,tier)
		if s.rod=="" or (s.holder>=0 and s.cast.is_empty()):continue
		request(s.rod,0)
		for key in ["bait","hook","leader","float","sinker","swivel"]:
			if s[key]!="":request(s[key],0)
	for p in ready.keys():
		if not wanted.has(p):ready.erase(p)

func poll():
	if pending.is_empty():return
	for p in pending.keys():
		var status:=ResourceLoader.load_threaded_get_status(p)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		var scene=ResourceLoader.load_threaded_get(p)
		if scene and wanted.has(p):ready[p]=scene
		pending.erase(p)

func finish():
	for p in pending:ResourceLoader.load_threaded_get(p)
	pending.clear();ready.clear();wanted.clear()
