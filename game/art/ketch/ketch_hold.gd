extends "res://hold.gd"

const FITTINGS=preload("res://art/ketch/ketch_hold.glb")
const CASK=preload("res://assets/cask.glb")
const CRATE=preload("res://assets/wooden_crate_01.glb")
func build(_beam:float,_loa:float,_detailed:=false):
	width=4.36;length=9.92
	var shell=FITTINGS.instantiate();add_child(shell)
	shell.find_child("FreightRacks",true,false).free()
	preload("res://art/ketch/beam.gd").fit(shell,["HoldCeilingAndSole","BulkheadsAndCompanion"])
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
		var half_width := working_half_width(q.y)-.19
		q.x=clampf(q.x,-half_width,half_width)
		# Leave room for the aft doorway and its open leaf.
		if absf(q.y-3.15)<.24 and absf(q.x)>.28:continue
		if q.y>3.37:q.x=clampf(q.x,-.27,.28)
		result=q
	return result


static func working_half_width(z:float)->float:
	# The inside of the curved hull tapers toward either end of the hold.
	return minf(lerpf(1.48,2.11,clampf((z+4.32)/2.10,0.,1.)),lerpf(2.11,1.13,clampf((z-1.9)/3.73,0.,1.)))
