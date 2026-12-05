extends RefCounted
# Endpoints are measured on the model's mast tops. Each climb stays in hull space.
var ways:Array=[]
var chosen:=-1
var progress:=0.
var game

func fit(owner_game):
	game=owner_game
	reset()
	ways.clear()
	if game.vessel.ketch:
		add_way(-2.30,10.67,.31)
		add_way(3.13,7.98,.30)
	elif game.vessel.merchant or game.vessel.ocean_rig:
		add_way(-6.,13.67,.72)
		add_way(.66,15.68,.72)

func add_way(z:float,height:float,side:float):
	var rig=game.vessel.ocean_rig
	var top:=Vector3(side,height,z)
	if rig:
		top=rig.fitting(top)*rig.scale
		z*=rig.scale.z
	var step_z:=z+.36
	var x:float=game.stow.half_width(step_z)-.40
	var base:=Vector3(x,game.stow.deck_top(step_z,x),step_z)
	ways.append([base,top])

func reset():
	chosen=-1
	progress=0.

func nearby()->int:
	if game.helm or game.ashore or game.below or game.station!="" or game.econ.carry_id!="" or game.passage.route!=game.passage.FREE:return -1
	for i in ways.size():
		var base:Vector3=ways[i][0]
		if game.deck.distance_to(Vector2(base.x,base.z))<.85:return i
	return -1

func board()->bool:
	var index:=nearby()
	if index<0:return false
	if game.angling.equipped:game.angling.put_away(false)
	chosen=index
	progress=.015
	game.station="lookout"
	game.deck=Vector2(ways[index][0].x,ways[index][0].z)
	return true

func move(dt:float,input:float):
	if chosen<0 or chosen>=ways.size():reset();game.station="";return
	var base:Vector3=ways[chosen][0]
	var top:Vector3=ways[chosen][1]
	progress=clampf(progress+input*dt*1.5/base.distance_to(top),0.,1.)
	if progress<=0.:
		game.deck=Vector2(base.x,base.z)
		game.station=""
		reset()

func eye()->Vector3:
	var way:Array=ways[chosen]
	return game.vessel.to_global(way[0].lerp(way[1],progress)+Vector3.UP*1.57)
