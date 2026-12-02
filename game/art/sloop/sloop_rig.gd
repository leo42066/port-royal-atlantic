extends Node3D

const MODEL=preload("res://art/sloop/sloop_structure.glb")
const CANVAS=preload("res://art/sloop/sloop_canvas.glb")
const CLOTH_SHADER=preload("res://art/sloop/working_canvas.gdshader")
const GOOSENECK=Vector3(0,3.05,-1.28)
const MASTHEAD=Vector3(0,9.79,-1.28)
var traveller:=Node3D.new()
var gaff:Node3D
var tiller:Node3D
var compass:Node3D
var blocks:Array[Node3D]=[]
var cords:Array[MeshInstance3D]=[]
var fabrics:Array[ShaderMaterial]=[]
var boom_angle:=0.
var rudder_angle:=0.
var hatch_hinges:Array[Node3D]=[]
var hatch_angle:=0.
var hatch_target:=0.

func build():
	var hull:=MODEL.instantiate()
	add_child(hull)
	add_child(traveller)
	traveller.position=GOOSENECK
	var boom:Node3D=hull.find_child("MainBoom",true,false)
	gaff=hull.find_child("Gaff",true,false)
	boom.reparent(traveller,false)
	gaff.reparent(traveller,false)
	tiller=hull.find_child("SteeringGear",true,false)
	compass=hull.find_child("CompassCard",true,false)
	for direction in [-1.,1.]:
		var leaf:MeshInstance3D=hull.find_child("PortHatchLeaf" if direction<0. else "StarboardHatchLeaf",true,false)
		var hinge:=Node3D.new()
		add_child(hinge)
		hinge.position=Vector3(direction*.49,1.251,.08)
		leaf.reparent(hinge,false)
		leaf.position=-hinge.position
		leaf.layers=3
		hatch_hinges.append(hinge)
	var canvas:=CANVAS.instantiate()
	add_child(canvas)
	for sail_name in ["Mainsail","Headsail"]:
		var mi:MeshInstance3D=canvas.find_child(sail_name,true,false)
		if sail_name=="Mainsail":mi.reparent(traveller,false)
		mi.extra_cull_margin=8.
		for surface in mi.mesh.get_surface_count():
			var src:=mi.mesh.surface_get_material(surface) as BaseMaterial3D
			var mat:=ShaderMaterial.new()
			mat.shader=CLOTH_SHADER
			mat.set_shader_parameter("textile",src.albedo_texture)
			mat.set_shader_parameter("dye",src.albedo_color)
			mat.set_shader_parameter("cloth",src.resource_name.ends_with("linen"))
			mat.set_shader_parameter("jib",sail_name=="Headsail")
			fabrics.append(mat)
			mi.set_surface_override_material(surface,mat)
	var block=hull.find_child("SheaveBlock",true,false)
	block.reparent(self,false)
	blocks.append(block)
	for i in 4:
		var copy=block.duplicate()
		add_child(copy)
		blocks.append(copy)
	var rope:=StandardMaterial3D.new()
	rope.albedo_color=Color("#af936d")
	rope.roughness=.86
	var strand:=CylinderMesh.new()
	strand.top_radius=.012;strand.bottom_radius=.012
	strand.height=1.;strand.radial_segments=9;strand.rings=0;strand.material=rope
	for i in 12:
		var line:=MeshInstance3D.new()
		line.mesh=strand
		add_child(line)
		cords.append(line)

func span(line:MeshInstance3D,a:Vector3,b:Vector3):
	var delta=b-a
	var up=delta.normalized()
	var cross=up.cross(Vector3.RIGHT if absf(up.x)<.9 else Vector3.FORWARD).normalized()
	line.transform=Transform3D(Basis(cross,delta,cross.cross(up)),(a+b)*.5)

func animate(dt:float,trim:float,wind:float,hoist:float,seconds:float,helm:float):
	var reach=maxf(.05,minf(absf(wind)*.88,.08+trim*1.39))
	boom_angle=lerp_angle(boom_angle,-signf(wind)*reach,1.-exp(-3.1*dt))
	traveller.rotation.y=boom_angle
	var gaff_angle=lerpf(.07,.476,hoist)
	gaff.position=Vector3(0,.12+5.58*hoist,.085)
	gaff.rotation.x=-gaff_angle
	var flutter=1.-smoothstep(.25,1.12,absf(wind))
	for material in fabrics:
		material.set_shader_parameter("hoist",hoist)
		material.set_shader_parameter("pressure",-signf(wind)*lerpf(.26,1.,1.-flutter))
		material.set_shader_parameter("luff",flutter)
		material.set_shader_parameter("clock",fposmod(seconds,3600.))
	# Both falls reeve through the moving boom block and the fixed sheet block.
	var upper=traveller.transform*Vector3(0,.072,4.79)
	var lower=Vector3(.77,1.65,3.48)
	var throat=traveller.transform*gaff.transform*Vector3(0,.09,.09)
	var peak=traveller.transform*gaff.transform*Vector3(0,.065,2.27)
	var mast=MASTHEAD+Vector3.UP*.055
	blocks[0].position=upper;blocks[1].position=lower
	blocks[2].position=throat;blocks[3].position=peak
	blocks[4].position=mast
	var aft=[lower+Vector3(-.045,.045,0),upper+Vector3(-.045,-.03,0),lower+Vector3(.018,.04,0),upper+Vector3(.024,-.035,0),Vector3(1.20,1.28,2.63)]
	for i in 4:span(cords[i],aft[i],aft[i+1])
	span(cords[4],throat,mast+Vector3.LEFT*.05)
	span(cords[5],mast+Vector3.RIGHT*.05,peak)
	span(cords[6],peak+Vector3.BACK*.048,mast+Vector3.BACK*.11)
	span(cords[7],mast,Vector3(1.29,1.56,-.39))
	var clew=Vector3(0,2.69,-2.06)
	span(cords[8],clew,Vector3(-1.29,1.56,-.91))
	span(cords[9],clew,Vector3(1.29,1.56,-.91))
	var jibhead=Vector3(0,2.44,-6.98).lerp(Vector3(0,9.76,-1.34),lerpf(.022,1.,hoist))
	span(cords[10],jibhead,mast);span(cords[11],mast+Vector3.LEFT*.035,Vector3(-1.29,1.55,-.39))
	rudder_angle=lerp_angle(rudder_angle,clampf(helm,-1.,1.)*.48,1.-exp(-dt*4.))
	tiller.rotation.y=rudder_angle
	hatch_angle=move_toward(hatch_angle,hatch_target,dt*2.22)
	hatch_hinges[0].rotation.z=hatch_angle
	hatch_hinges[1].rotation.z=-hatch_angle
	compass.rotation.y=-get_parent().rotation.y

const STATION_Z=[-5.18,-4.9,-4.2,-3.2,-2.1,-.8,.5,1.8,3.1,4.3,5.12]
const HALF_BEAM=[.025,.19,.64,1.095,1.41,1.602,1.65,1.617,1.50,1.32,1.10]
const WINDLASS=Rect2(-.89,-3.30,1.78,.59)
const BINNACLE=Rect2(.26,3.30,.66,.66)
func deck_step(start:Vector2,delta:Vector2,freight:Node3D)->Vector2:
	var point=start
	for axis in [Vector2(delta.x,0),Vector2(0,delta.y)]:
		var q:Vector2=point+axis
		q.y=clampf(q.y,-4.12,4.36)
		for i in range(1,STATION_Z.size()):
			if q.y<=STATION_Z[i]:
				var w=lerpf(HALF_BEAM[i-1],HALF_BEAM[i],inverse_lerp(STATION_Z[i-1],STATION_Z[i],q.y))-.21
				q.x=clampf(q.x,-w,w)
				break
		if q.distance_to(Vector2(0,-1.28))<.31 or WINDLASS.has_point(q) or BINNACLE.has_point(q):continue
		var blocked=false
		for package in freight.get_children():
			var d=q-Vector2(package.position.x,package.position.z)
			if absf(d.x)<.36 and absf(d.y)<.37:
				blocked=true
				break
		if not blocked:point=q
	return point
