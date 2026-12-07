extends Node3D
const Rules=preload("res://career/trial_balance.json")
var game
var patches:Array[Dictionary]=[]
var mass_kg:=0.
var moment:=Vector3.ZERO
var armed:=false
var tool:Node3D
var player:AudioStreamPlayer3D
var impact:AudioStreamWAV
var cooldown:=0.
var elapsed:=0.
var exposure:=0.
var cracked:StandardMaterial3D

func finish(color:Color,roughness:float)->StandardMaterial3D:
	var material:=StandardMaterial3D.new()
	material.albedo_color=color
	material.roughness=roughness
	return material

func wood(parent:Node3D,size:Vector3,at:Vector3,material:Material)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	var mesh:=BoxMesh.new()
	mesh.size=size;node.mesh=mesh;node.material_override=material
	parent.add_child(node);node.position=at
	return node

func rounded_wood(parent:Node3D,top:float,bottom:float,h:float,at:Vector3,mat:Material,sides:int)->MeshInstance3D:
	var node:=MeshInstance3D.new();var mesh:=CylinderMesh.new()
	mesh.height=h;mesh.top_radius=top;mesh.bottom_radius=bottom;mesh.radial_segments=sides;mesh.rings=1
	node.mesh=mesh;node.material_override=mat;parent.add_child(node);node.position=at
	return node

func deck_sheet(at:Vector3,span:Vector3,index:int)->ArrayMesh:
	var surface=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring:=PackedVector3Array()
	for i in 22:
		var angle:=TAU*i/22.;var radius:=.82+.16*sin(index*1.7+i*3.87)+.04*cos(i*1.2)
		var x:=span.x*.55*signf(cos(angle))*sqrt(absf(cos(angle)))*radius
		var z:=span.z*.55*signf(sin(angle))*sqrt(absf(sin(angle)))*radius
		var height:float=game.stow.deck_top(at.z+z,at.x+x)-at.y+.035
		ring.append(Vector3(x,height,z))
	for i in ring.size():
		for point in [Vector3.UP*.015,ring[i],ring[(i+1)%ring.size()]]:
			surface.set_normal(Vector3.UP);surface.add_vertex(point)
	return surface.commit()

func setup(g):
	game=g
	g.vessel.add_child(self)
	tool=Node3D.new();g.eye.add_child(tool)
	var haft:=rounded_wood(tool,.024,.018,.36,Vector3.ZERO,finish(Color("#8c684c"),.82),12)
	haft.rotation.z=-.16
	var face:=rounded_wood(tool,.060,.058,.155,Vector3(.028,.145,0),finish(Color("#876c51"),.73),12)
	face.rotation.z=PI*.5
	for side in [-1.,1.]:
		var ferrule:=rounded_wood(tool,.061,.061,.012,Vector3(.028+side*.068,.145,0),finish(Color("#665d50"),.54),12)
		ferrule.rotation.z=PI*.5
	tool.position=Vector3(.24,-.24,-.47)
	tool.rotation.x=-.37;tool.hide()
	player=AudioStreamPlayer3D.new();add_child(player)
	var wave:=AudioStreamWAV.new()
	wave.format=AudioStreamWAV.FORMAT_16_BITS;wave.mix_rate=22050
	var buffer:=PackedByteArray();buffer.resize(5292)
	var rng:=RandomNumberGenerator.new();rng.seed=652817
	for i in 2646:
		var t:=float(i)/22050.
		var ringing:=sin(t*TAU*1193.)*.27+sin(t*TAU*2540.)*.17
		var noise:=rng.randf_range(-1.,1.)*(.8 if t<.028 else .45)
		buffer.encode_s16(2*i,roundi(22000.*exp(-t*42.)*(ringing+noise)))
	wave.data=buffer;impact=wave;player.stream=impact
	var frost:=ShaderMaterial.new();frost.shader=preload("res://career/hoarfrost.gdshader")
	cracked=finish(Color("#96adb4"),.67)
	var length:float=g.Fleet.LENGTH[g.econ.hull]
	var step:=length*.13
	for row in 6:
		var z:float=(row-2.5)*step
		for side in [-1.,1.]:
			var edge:float=g.stow.half_width(z)*float(side)
			var x:=edge*.53
			var y:float=g.stow.deck_top(z,x)
			var deck_size:=Vector3(absf(edge)*.73,.08,step*.89)
			add_patch("deck",Vector3(x,y+.018,z),deck_size,deck_size.x*deck_size.z,frost)
			var rail:=Vector3(edge*.95,g.stow.deck_top(z,edge)+.48,z)
			add_patch("rail",rail,Vector3(.095,.13,step*.95),step*.26,frost)
	var masts:Array=g.Fleet.MASTS[g.econ.hull]
	if masts.is_empty():masts=[[-1.28,9.8]]
	for mast in masts:
		var max_h:float=mast[1]
		for level in 3:
			var y:float=lerpf(g.vessel.deck_height()+1.2,max_h*.89,level*.5)
			add_patch("rigging",Vector3(.04,y,mast[0]),Vector3(.18,maxf(.7,max_h*.15),.19),max_h*.21,frost)
	set_process(false)

func _exit_tree():
	if is_instance_valid(tool):tool.queue_free()

func add_patch(kind:String,at:Vector3,size:Vector3,area:float,material:Material):
	var mesh=wood(self,size,at,material)
	if kind=="deck":mesh.mesh=deck_sheet(at,size,patches.size())
	elif kind=="rail":
		var strip:=CapsuleMesh.new();strip.radius=.047;strip.height=size.z;strip.radial_segments=8;strip.rings=2
		mesh.mesh=strip;mesh.rotation.x=PI*.5
	mesh.hide()
	patches.append({"kind":kind,"at":at,"mesh":mesh,"area":area,"kg":0.,"size":size})

func state()->Dictionary:
	var weights:=PackedFloat32Array()
	for patch in patches:weights.append(patch.kg)
	return {"kg":weights,"exposure":exposure}

func restore(saved:Dictionary):
	var weights=saved.get("kg",PackedFloat32Array())
	for i in patches.size():
		patches[i].kg=maxf(0.,float(weights[i])) if i<weights.size() else 0.
	exposure=float(saved.get("exposure",0.))
	refresh()

func refresh():
	mass_kg=0.;moment=Vector3.ZERO
	for patch in patches:
		var mass:float=patch.kg
		mass_kg+=mass;moment+=Vector3(patch.at)*mass
		var coverage:=clampf(mass/(float(patch.area)*6.),0.,1.)
		patch.mesh.visible=coverage>.012
		var span:=sqrt(coverage)
		patch.mesh.scale=Vector3(maxf(.005,span),maxf(.005,coverage),maxf(.005,span) if patch.kind!="rigging" else maxf(.005,coverage))

func advance(seconds:float,air:Dictionary,relative_wind:Vector2,spray:float):
	if not air.has("temperature_c"):return
	var degrees:float=air.temperature_c
	var sea_c:float=air.get("water_temperature_c",air.get("sea_surface_temperature_c",NAN))
	var wet:=clampf(spray+float(air.get("precipitation",0.))*.65,0.,1.5)
	if is_finite(sea_c):wet*=clampf((12.-sea_c)/10.,.08,1.)
	var freeze:=clampf((-degrees-.3)/7.,0.,2.)*wet
	var loss:=maxf(0.,degrees)*float(Rules.data.melt_kg_m2_hour_degree)
	if freeze<=0. and (mass_kg<=0. or loss<=0.):return
	for patch in patches:
		var cross:float=relative_wind.x*signf(patch.at.x)
		var upwind:=clampf(1.+cross*.58,.35,1.65)
		var profile:float=1.55 if patch.kind=="rigging" else (1.30 if patch.kind=="rail" else .65)
		var rate:float=freeze*Rules.data.icing_kg_m2_hour*profile*upwind-loss
		patch.kg=clampf(patch.kg+rate*patch.area*seconds/3600.,0.,patch.area*48.)
	refresh()

func tick(dt:float,conditions:Dictionary):
	cooldown=maxf(0.,cooldown-dt)
	if armed and (game.ashore or game.below or game.helm or game.econ.carry_id!="" or not game.econ.gear.get("mallet",false)):put_away()
	if armed:tool.rotation.x=-.37-.85*sin(PI*clampf(cooldown/.42,0.,1.))
	elapsed+=dt
	if elapsed<1.:return
	var seconds:=elapsed;elapsed=0.
	var wind:float=conditions.get("sustained_ms",0.)
	var spray:=smoothstep(2.,14.,wind)*(.27 if game.tied else 1.)
	advance(seconds,conditions,Vector2(sin(game.apparent),-cos(game.apparent)),spray)
	if conditions.has("temperature_c"):
		var effective:float=conditions.temperature_c
		if game.econ.gear.get("coat_worn",false):effective+=Rules.data.coat_warmth_c
		var cold:=float(Rules.data.exposure_threshold_c)-effective
		if game.below or game.in_aft_cabin() or (game.ashore and game.page=="desk"):cold=-5.
		exposure=clampf(exposure+seconds*(minf(2.,cold/6.) if cold>0. else -1.)/(60.*Rules.data.exposure_minutes),0.,1.)

func equip():
	if game.ashore or game.below or game.helm or not game.econ.gear.get("mallet",false):return
	if game.angling.equipped:game.angling.put_away(false)
	game.sea_work.hook.reset()
	armed=true;tool.show()
	game.ui.message("Ice mallet · aim at nearby ice and left click · right click to stow")

func put_away():
	armed=false
	if is_instance_valid(tool):tool.hide()

func aimed()->int:
	var best:=2.65
	var choice:=-1
	var eye:=to_local(game.eye.global_position)
	var forward:Vector3=global_basis.inverse()*(-game.eye.global_basis.z)
	for i in patches.size():
		var patch:=patches[i]
		if patch.kg<=.005:continue
		var half:Vector3=patch.size*.5+Vector3.ONE*.10
		var box:=AABB(patch.at-half,2.*half)
		var hit=box.intersects_ray(eye,forward)
		if hit!=null and eye.distance_to(hit)<best:
			best=eye.distance_to(hit);choice=i
	return choice

func strike()->float:
	if not armed or cooldown>0.:return 0.
	cooldown=.42
	var index:=aimed()
	if index<0:return 0.
	var patch:=patches[index]
	var removed:=minf(patch.kg,1.5+patch.area*.22)
	patch.kg-=removed
	if not game.muted:player.position=patch.at;player.play()
	var surface:=Vector3(patch.at)+Vector3.UP*float(patch.size.y)*.48
	for arm in 3:
		var crack=wood(self,Vector3(.012,.007,.11),surface+Vector3(.026*arm,0.,.04*arm),cracked)
		crack.rotation.y=arm*1.85
		var fade=crack.create_tween()
		fade.tween_interval(.24);fade.tween_callback(crack.queue_free)
	for i in 6:
		var v:=Vector3(sin(i*2.4),.8+i*.05,cos(i*2.4))
		var chip=wood(self,Vector3(.035,.024,.065)*(1.+i*.18),patch.at,cracked)
		var tween=chip.create_tween()
		tween.tween_property(chip,"position",Vector3(patch.at)+v*.19,.12)
		tween.tween_property(chip,"position",Vector3(patch.at)+Vector3(v.x*.26,-.34,v.z*.26),.27)
		tween.tween_callback(chip.queue_free)
	refresh()
	return removed
