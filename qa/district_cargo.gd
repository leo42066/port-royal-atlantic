extends SceneTree
func _initialize():call_deferred("run")
func walk(g,points):
	for target:Vector2 in points:
		for i in ceili(g.foot.distance_to(target)*23.)+20:
			if g.foot.distance_to(target)<.09:break
			g.apply_walk(g.foot.direction_to(target),1./60.)
		if g.foot.distance_to(target)>.12:
			print("BLOCKED ",g.foot," to ",target)
			return false
	return true
func exercise(g,id):
	var town:Dictionary=g.atlas.ports[id]
	g.new_game(id)
	await process_frame
	var initial:Vector2=g.p
	g.interact()
	if g.tied:return "lines"
	for tick in 240:g._physics_process(1./60.)
	if g.p.distance_to(initial)<1.:return "departure"
	g.new_game(id)
	await process_frame
	g.helm=false;g.station=""
	g.deck=g.passage.deck_end
	var side=signf(g.passage.rail_end.x-g.passage.deck_end.x)
	for i in 360:
		g.apply_walk(Vector2(side,0),1./60.)
		if g.ashore:break
	if not g.ashore:return "disembark"
	var office=town.city.waterfront.office.path.duplicate()
	if not walk(g,office):return "office approach"
	g.interact()
	if g.page!="desk" or g.journal_page!="clerk":return "clerk"
	g.desk_cmd("sign",0)
	if g.econ.lots.is_empty() or g.econ.packages.is_empty():return "contract signing"
	g.resume();g.dirty_loads=true
	office.reverse()
	if not walk(g,office):return "office return"
	var path=town.city.waterfront.receiving.path.duplicate()
	if not walk(g,path):return "warehouse approach"
	await process_frame
	await process_frame
	var h=g.ocean.harbors[id]
	if not h.loads.get_child_count():return "staging"
	var obj=h.loads.get_child(0)
	var p=Vector2(obj.position.x,obj.position.z)
	var entry=p+p.direction_to(g.foot)*1.3
	if not walk(g,[entry]):return "pickup point"
	await process_frame
	g.eye.look_at(obj.global_position)
	var msg=g.stow.handle()
	var carry=g.econ.carry_id
	if carry=="":return "pickup "+msg
	path.reverse()
	if not walk(g,path):return "freight return"
	if not walk(g,[Vector2(-4.,g.passage.pier_end.y)]):return "pier"
	for i in 360:
		g.apply_walk(Vector2.RIGHT,1./60.)
		if not g.ashore:break
	if g.ashore or g.econ.carry_id!=carry:return "boarding or lost freight"
	return ""
func run():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var tally=0
	var fail=0
	for id in g.atlas.ports.size():
		var town:Dictionary=g.atlas.ports[id]
		if not town.city.has("district"):continue
		tally+=1
		var outcome=await exercise(g,id)
		if outcome!="":fail+=1
		print("DISTRICT ",town.name," ",town.city.buildings.size()," buildings ",outcome if outcome!="" else "freight aboard")
	print("DISTRICTS ",tally," failed ",fail)
	quit(int(fail>0 or tally!=12))
