extends Node3D

const Beam=preload("res://art/ketch/beam.gd")
const HULL="res://art/ketch/ketch_structure.glb"
const SAILS="res://art/ketch/ketch_canvas.glb"
const CLOTH=preload("res://art/ketch/ketch_canvas.gdshader")
const SPARS=["CourseYard","TopsailYard","LateenYard"]
const SAIL_NAMES=["MainCourse","MainTopsail","LateenMizzen"]
const PIVOTS=[Vector3(0,9.53,-2.30),Vector3(0,13.34,-2.46),Vector3(-.39,5.03,3.13)]
# Keep the course head on its yard and lift its foot above the helm sightline.
const COURSE_DEPTH_RATIO := 0.52
const OFFSETS=[Vector3(0,0,-.34),Vector3(0,0,-.25),Vector3.ZERO]
const STATIONS=[-7.46,-6.9,-6.,-4.7,-3.35,-1.6,.2,2.,3.7,5.,6.2,7.,7.46]
const WIDTHS=[.036,.53,1.12,1.73,2.06,2.25,2.30,2.23,2.03,1.69,1.22,.66,.065]
var yards:Array[Node3D]=[]
var fabric:Array[ShaderMaterial]=[]
var leads:Array[MeshInstance3D]=[]
var covers:Array[Node3D]=[]
var rudder:Node3D
var anchor:Node3D
var ground_point:=Vector3.ZERO
var paid_out:=false
var hatch_angle:=0.
var hatch_target:=0.
var helm_angle:=0.

func build():
	var hull=preload("res://art/fleet_detail.gd").scene(self,HULL).instantiate()
	var sails=preload("res://art/fleet_detail.gd").scene(self,SAILS).instantiate()
	add_child(hull);add_child(sails)
	Beam.fit(hull,["CarvelHull","InboardRails","CaulkedDeck","MastsAndTops","ShroudsRatlinesAndStays","WindlassAndBitts","Cathead"])
	for i in 3:
		var yard=Node3D.new()
		add_child(yard);yard.position=PIVOTS[i];yards.append(yard)
		var spar:Node3D=hull.find_child(SPARS[i],true,false)
		spar.reparent(yard,false);spar.position=OFFSETS[i]
		var panel:MeshInstance3D=sails.find_child(SAIL_NAMES[i],true,false)
		panel.reparent(yard,false);panel.position=OFFSETS[i];panel.extra_cull_margin=7.
		if i==0:
			panel.scale.y=COURSE_DEPTH_RATIO
		for j in panel.mesh.get_surface_count():
			var source=panel.mesh.surface_get_material(j)
			var material=ShaderMaterial.new()
			material.shader=CLOTH
			material.set_shader_parameter("cut",i)
			material.set_shader_parameter("linen",source.albedo_texture)
			material.set_shader_parameter("dye",source.albedo_color)
			material.set_shader_parameter("cloth",source.resource_name.ends_with("linen"))
			panel.set_surface_override_material(j,material);fabric.append(material)
	anchor=hull.find_child("BowerAnchor",true,false)
	rudder=hull.find_child("RudderAndTiller",true,false)
	preload("res://open_companionway.gd").remove_compass(hull)
	for side in [-1.,1.]:
		var hinge=Node3D.new();add_child(hinge)
		hinge.position=Vector3(side*.695,1.772,.02)
		var cover=hull.find_child("PortCover" if side<0 else "StarboardCover",true,false)
		cover.reparent(hinge,false);cover.position=-hinge.position;cover.layers=3
		covers.append(hinge)
	var hemp=StandardMaterial3D.new();hemp.albedo_color=Color("#c4a781");hemp.roughness=.91
	hemp.albedo_texture=preload("res://art/sloop/sloop_structure_hemp_lay.jpg")
	hemp.uv1_scale=Vector3(1.,15.,1.)
	var rope=CylinderMesh.new();rope.height=1.;rope.top_radius=.014;rope.bottom_radius=.014
	rope.radial_segments=8;rope.rings=0;rope.material=hemp
	for i in 21:
		var strand=MeshInstance3D.new();strand.mesh=rope;add_child(strand);leads.append(strand)
	span(20,Vector3(Beam.outward(-2.14),2.34,-5.12),anchor.position)
	animate(1.,.42,1.,.48,0.,0.)

func span(i:int,a:Vector3,b:Vector3):
	var dir=b-a
	var up=dir.normalized()
	var crossbar=up.cross(Vector3.FORWARD if absf(up.z)<.9 else Vector3.RIGHT).normalized()
	leads[i].transform=Transform3D(Basis(crossbar,dir,crossbar.cross(up)),(a+b)*.5)

func animate(dt:float,trim:float,wind:float,hoist:float,time:float,helm:float):
	var side=signf(wind)
	var angle=absf(wind)
	var brace=-side*clampf((PI-angle)*.57+.17-trim*.24,0.,1.06)
	var aft=-side*minf(angle*.86,.065+trim*1.29)
	var smoothing=1.-exp(-dt*3.1)
	for i in 3:
		var yard=yards[i]
		yard.rotation.y=lerp_angle(yard.rotation.y,aft if i==2 else brace*(1. if i==0 else .94),smoothing)
	var upper_set=smoothstep(.24,.97,hoist)
	yards[1].position.y=lerpf(10.92,13.34,upper_set)
	var base_set=clampf(hoist*1.29,0.,1.)
	var pressure=clampf((angle-.37)/1.08,-.32,1.)
	var luff=1.-smoothstep(.26,1.14,angle)
	for mat in fabric:
		var idx:int=mat.get_shader_parameter("cut")
		mat.set_shader_parameter("hoist",upper_set if idx==1 else (hoist if idx==2 else base_set))
		mat.set_shader_parameter("pressure",-side*(1.-luff*.82) if idx==2 else pressure)
		mat.set_shader_parameter("luff",luff);mat.set_shader_parameter("clock",fposmod(time,3600.))
	for i in 2:
		var yard=yards[i].transform
		var width=4.72 if i==0 else 3.16
		var end_width=5.02 if i==0 else 3.66
		var sail_height=5.76 if i==0 else 3.38
		var drop=lerpf(.042,1.,base_set if i==0 else upper_set)
		for j in 2:
			var sign_x=-1. if j==0 else 1.
			var tip=yard*(OFFSETS[i]+Vector3(sign_x*width*.955,-.069,0))
			var top=Vector3(0,10.76,-2.30) if i==0 else Vector3(0,14.08,-2.46)
			span(i*6+j,tip,top)
			span(i*6+2+j,tip,Vector3(Beam.outward(sign_x*(1.73 if i==0 else 1.92)),2.17,3.02 if i==0 else 1.95))
			var clew_y=lerpf(-.18,-sail_height,drop)
			if i==0:clew_y*=COURSE_DEPTH_RATIO
			var clew=yard*(OFFSETS[i]+Vector3(sign_x*lerpf(4.51 if i==0 else 2.97,end_width,drop),clew_y,.34*drop-.066))
			var lead=Vector3(Beam.outward(sign_x*2.02),2.04,.35) if i==0 else yards[0].transform*(OFFSETS[0]+Vector3(sign_x*4.45,-.067,0))
			span(i*6+4+j,clew,lead)
	var aft_yard=yards[2].transform
	# The raised lateen yard is slung below the masthead, inboard of its peak.
	var sling=aft_yard*Vector3(-.099,2.34,.58)
	var mizzenhead=Vector3(0,8.08,3.13)
	span(12,sling,mizzenhead)
	span(13,mizzenhead,Vector3(Beam.outward(1.71),1.89,4.46))
	var aft_clew=aft_yard*Vector3(-.046,lerpf(.02,.56,lerpf(.055,1.,hoist)),lerpf(-1.25,3.46,lerpf(.055,1.,hoist)))
	span(14,aft_clew,Vector3(.55,2.22,6.45))
	span(15,aft_clew+Vector3(0,.01,.015),Vector3(-.55,2.22,6.45))
	for j in 2:
		var side_x=-1. if j==0 else 1.
		var top=yards[j].transform*OFFSETS[j]
		span(16+2*j,top,Vector3(side_x*.1,10.82 if j==0 else 14.14,top.z+.18))
		span(17+2*j,Vector3(side_x*.1,10.82 if j==0 else 14.14,top.z+.19),Vector3(Beam.outward(side_x*1.88),1.92,-3.38))
	helm_angle=lerp_angle(helm_angle,clampf(helm,-1.,1.)*.46,1.-exp(-dt*4.2))
	rudder.quaternion=Quaternion(Vector3(0,1.,.15).normalized(),helm_angle)
	hatch_angle=move_toward(hatch_angle,hatch_target,dt*2.4)
	covers[0].rotation.z=hatch_angle;covers[1].rotation.z=-hatch_angle

func ground_tackle(dt:float,anchored:bool,atlas):
	var stowed=Vector3(Beam.outward(-2.14),2.19,-5.12)
	if anchored and not paid_out:
		ground_point=to_global(stowed)+Vector3(atlas.scene_origin)
		ground_point.y=minf(ground_point.y,atlas.height_at(Vector2(ground_point.x,ground_point.z))+1.35)
	paid_out=anchored
	anchor.position=anchor.position.move_toward(to_local(ground_point-Vector3(atlas.scene_origin)) if anchored else stowed,dt*1.9)
	span(20,Vector3(Beam.outward(-2.14),2.34,-5.12),anchor.position)

static func deck_y(z:float,x:float)->float:
	return 1.53+.365*pow(maxf(-z/7.46,0),2.55)+.265*pow(maxf(z/7.46,0),2.3)-.017*pow(Beam.original(x),2.)

func within_rail(p:Vector2)->Vector2:
	p.y=clampf(p.y,-6.53,6.52)
	for i in range(1,STATIONS.size()):
		if p.y<=STATIONS[i]:
			var w=Beam.outward(lerpf(WIDTHS[i-1],WIDTHS[i],inverse_lerp(STATIONS[i-1],STATIONS[i],p.y)))-.27
			p.x=clampf(p.x,-w,w);break
	return p

func obstructed(p:Vector2)->bool:
	return (p.distance_to(Vector2(0,-2.30))<.35 or p.distance_to(Vector2(0,3.13))<.30
		or Rect2(-1.21,-5.02,2.42,.61).has_point(p)
		or Rect2(-.83,-1.13,1.66,2.29).has_point(p))

func restore_footing(saved:Vector2)->Vector2:
	var p=within_rail(saved)
	if not obstructed(p):return p
	for distance in range(1,32):
		for side in [-1.,1.]:
			var q=within_rail(p+Vector2(side*distance*.08,0))
			if not obstructed(q):return q
	return Vector2(0,5.1)

func deck_step(start:Vector2,delta:Vector2,_freight:Node3D)->Vector2:
	var result=start
	for move in [Vector2(delta.x,0),Vector2(0,delta.y)]:
		var q=within_rail(result+move)
		if not obstructed(q):result=q
	return result
