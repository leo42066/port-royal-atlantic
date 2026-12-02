extends "res://hold.gd"

const FITTINGS=preload("res://art/ketch/ketch_hold.glb")
const CASK=preload("res://assets/cask.glb")
const CRATE=preload("res://assets/wooden_crate_01.glb")
func build(_beam:float,_loa:float,_detailed:=false):
	width=3.3;length=9.92
	var shell=FITTINGS.instantiate();add_child(shell)
	for part in shell.find_children("*","MeshInstance3D",true,false):part.layers=2
	for z in [-1.30,4.72]:
		var lamp=OmniLight3D.new()
		lamp.light_cull_mask=2;lamp.light_color=Color("#ffda9c")
		lamp.light_energy=1.32 if z<0 else .91
		lamp.omni_range=6.2 if z<0 else 3.6
		lamp.position=Vector3(.31 if z<0 else .27,1.62,z);add_child(lamp)
	var hatch_light=OmniLight3D.new()
	hatch_light.light_cull_mask=2;hatch_light.light_color=Color("#c2d1d1")
	hatch_light.light_energy=.46;hatch_light.omni_range=3.5
	hatch_light.position=Vector3(.01,1.81,.08);add_child(hatch_light)
	add_child(occupied)

func contents(lots:Array,goods:Dictionary,ports:Array):
	var signature=""
	for lot in lots:signature+=str([lot.id,lot.aboard,lot.good,lot.private,lot.dest])
	if signature==sig:return
	sig=signature
	for old in occupied.get_children():occupied.remove_child(old);old.queue_free()
	var slot=0
	for lot in lots:
		var barrel=goods.get(lot.good,["Barrel" if lot.good in ["Cooper’s empties","Ship’s stores"] else "Crate"])[0]=="Barrel"
		for i in mini(int(lot.aboard),40-slot):
			var bay=Node3D.new();occupied.add_child(bay)
			var side=1. if slot%2 else -1.
			bay.position=Vector3(side*.942,.072+floori(slot/20.)*.713,-3.42+(floori(slot/2.)%10)*.64)
			var load=(CASK if barrel else CRATE).instantiate();bay.add_child(load)
			load.scale=Vector3.ONE*(.615 if barrel else .218)
			if barrel:preload("res://ship_surface.gd").dress(load)
			for node in load.find_children("*","MeshInstance3D",true,false):node.layers=2
			var label=Label3D.new();bay.add_child(label)
			label.layers=2;label.font=preload("res://assets/title.ttf")
			label.text=str(lot.good).to_upper()+"\n"+("PRIVATE" if lot.private else str(ports[lot.dest].name).to_upper())
			label.font_size=23;label.pixel_size=.00095;label.modulate=Color("#eddbad")
			label.position=Vector3(-side*(.251 if barrel else .261),.32 if barrel else .14,0)
			label.rotation.y=-side*PI/2.;slot+=1

func walk_aisle(point:Vector2,delta:Vector2)->Vector2:
	var result=point
	for movement in [Vector2(delta.x,0),Vector2(0,delta.y)]:
		var q=result+movement
		q.y=clampf(q.y,-4.00,5.33)
		q.x=clampf(q.x,-.42,.42)
		# Leave room for the doorway, the open leaf and the port-side companion ladder.
		if absf(q.y-3.15)<.24:q.x=clampf(q.x,-.28,.28)
		if q.y>3.37:q.x=clampf(q.x,-.27,.28)
		if q.y>.22 and q.y<1.06:q.x=maxf(q.x,.10)
		result=q
	return result
