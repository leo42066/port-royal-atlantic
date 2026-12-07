extends SceneTree
var fails:=0
func _initialize():call_deferred("run")
func run():
	var a=load("res://atlas.gd").new();a.setup()
	var actor_script=preload("res://characters/harbor_actor.gd")
	var life=load("res://environment/atlantic_life.gd").new()
	var seen:=0
	for name in ["St. Augustine","Boston","Nagasaki"]:
		var id:int=a.ports.find_custom(func(t):return t.name==name)
		var h=load("res://harbor.gd").new();root.add_child(h);h.atlas=a;h.build(a.ports[id],id,null)
		var office:Dictionary=h.plan.waterfront.office
		var top:float=h.waterfront.SURFACES.data[office.spec.id].book[1]
		for actor in h.people:
			if actor.duty!="ledger":continue
			for sec in range(0,120):
				actor.update_actor(sec*.1,actor.to_global(Vector3(0.,1.6,1.8)),true)
				var bottom:float=actor.book.position.y-.001
				if bottom<top or bottom>top+.01:fails+=1
			seen+=1
		for role in h.plan.waterfront:
			var room:Dictionary=h.plan.waterfront[role]
			var board:String=h.waterfront.business(name,role).to_upper()
			var found:=0
			for lbl in h.find_children("*","Label3D",true,false):
				if lbl.text.replace("\n"," ")==board:found+=1
			if found!=1:fails+=1;print("SIGN face count ",name," / ",role,": ",found)
			for f in [-.1,.2]:
				var bird:Vector3=life.roof_perch(h,role,f)
				if not bird.is_finite():fails+=1
		h.free();await process_frame
	print("FITTINGS animated clerks=",seen," sites=3 failures=",fails)
	life.free();quit(int(fails>0 or seen!=3))
