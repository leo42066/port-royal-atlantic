extends "res://hold.gd"
const CASK=preload("res://assets/cask.glb")
const CRATE=preload("res://assets/wooden_crate_01.glb")
var rig
var plan:Array
var positions:=PackedVector3Array()
var packages:Array[String]=[]
var templates:Array=[]
var first_z:=0.
var last_z:=0.
func configure(model):
	rig=model;plan=rig.spec.hold
func build(_beam:float,_length:float,_detailed:=false):
	first_z=plan[6]-.76;last_z=plan[6]+(plan[2]-1)*plan[4]+.82
	length=last_z-first_z;width=2.*(1.52+(plan[1]/2-1)*plan[5])
	var shell=load("res://art/atlantic_fleet/"+rig.kind+"_hold.glb").instantiate();add_child(shell)
	for m in shell.find_children("*","MeshInstance3D",true,false):m.layers=2
	var roof=2.13*rig.scale.y+.16
	for z in [first_z+1.04,(first_z+last_z)*.5+1.18,last_z-.66,-2.34*rig.scale.z]:
		var lamp=OmniLight3D.new();lamp.light_cull_mask=2;lamp.light_color=Color("#ffd19b");lamp.light_energy=1.28;lamp.omni_range=6.
		lamp.position=Vector3(.38,roof-.42,z);add_child(lamp)
	for j in 2:
		var model=(CASK if j==0 else CRATE).instantiate();add_child(model)
		if j==0:preload("res://ship_surface.gd").dress(model)
		var parts:Array=[]
		var nodes=model.find_children("*","MeshInstance3D",true,false)
		if model is MeshInstance3D:nodes.append(model)
		for node in nodes:
			var local=global_transform.affine_inverse()*node.global_transform
			var factor=.615 if j==0 else .218
			parts.append([node.mesh,Transform3D(local.basis.scaled(Vector3.ONE*factor),local.origin*factor)])
		templates.append(parts);model.free()
	add_child(occupied)

func slot_position(index:int)->Vector3:
	var lanes=int(plan[1]);var rows=int(plan[2]);var row_size=lanes*int(plan[3])
	# Fill a bay before moving aft so the next delivery occupies a recognizable run of frames.
	var row=floori(index/float(row_size));var col=index%lanes;var tier=floori((index%row_size)/float(lanes))
	var x=.98+floori(col/2.)*float(plan[5])
	return Vector3(x*(1. if col%2 else -1.),.081+tier*.794,float(plan[6])+row*float(plan[4]))

func contents(lots:Array,goods:Dictionary,ports:Array):
	var signature=""
	for lot in lots:signature+=str([lot.id,lot.aboard,lot.good,lot.private,lot.dest])
	if signature==sig:return
	sig=signature;positions.clear();packages.clear()
	for old in occupied.get_children():occupied.remove_child(old);old.queue_free()
	var groups:Array=[[],[]]
	var ordered=lots.duplicate()
	ordered.sort_custom(func(a,b):return int(a.id)<int(b.id) if a.dest==b.dest else int(a.dest)<int(b.dest))
	var row_names={}
	for lot in ordered:
		var barrel=goods.get(lot.good,["Barrel" if lot.good in ["Cooper’s empties","Ship’s stores"] else "Crate"])[0]=="Barrel"
		var destination=str(ports[lot.dest].name) if lot.dest>=0 and lot.dest<ports.size() and not lot.private else "Private trade"
		var title=str(lot.good)+" · "+destination
		for i in mini(int(lot.aboard),int(plan[0])-positions.size()):
			var slot=positions.size();var p=slot_position(slot);positions.append(p);packages.append(title);groups[0 if barrel else 1].append(p)
			var row=floori(slot/float(int(plan[1])*int(plan[3])))
			var key=Vector2i(row,1 if p.x>0 else -1)
			if not row_names.has(key):row_names[key]=[]
			if not destination in row_names[key]:row_names[key].append(destination)
	for j in 2:
		if groups[j].is_empty():continue
		for part in templates[j]:
			var batch=MultiMesh.new();batch.transform_format=MultiMesh.TRANSFORM_3D;batch.mesh=part[0];batch.instance_count=groups[j].size()
			for i in groups[j].size():
				var xform:Transform3D=part[1];xform.origin+=groups[j][i];batch.set_instance_transform(i,xform)
			var visible_mesh=MultiMeshInstance3D.new();visible_mesh.multimesh=batch;visible_mesh.layers=2;occupied.add_child(visible_mesh)
	for key in row_names:
		var placard=Label3D.new();placard.font=preload("res://assets/title.ttf");placard.layers=2
		placard.font_size=22;placard.pixel_size=.0015;placard.modulate=Color("#eadcb7")
		placard.text=" / ".join(row_names[key]).to_upper();placard.position=Vector3(key.y*.641,.765,plan[6]+key.x*plan[4])
		placard.rotation.y=-key.y*PI/2.;occupied.add_child(placard)

func observed(eye:Vector3,forward:Vector3)->String:
	var best=2.9;var title=""
	for i in positions.size():
		var d=positions[i]+Vector3.UP*.26-eye;var t=d.dot(forward)
		if t<.10 or t>best:continue
		if (d-forward*t).length()<.30:best=t;title=packages[i]
	return title
func walk_aisle(point:Vector2,delta:Vector2)->Vector2:
	var p=point+delta;p.x=clampf(p.x,-.40,.40);p.y=clampf(p.y,first_z+.33,last_z-.33)
	var hatch=-2.34*rig.scale.z
	if p.y>hatch-.17 and p.y<hatch+.90:p.x=maxf(p.x,.10)
	return p
