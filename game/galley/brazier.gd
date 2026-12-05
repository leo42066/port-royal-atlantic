extends Node3D
const Surface=preload("res://galley/surface.gdshader")
const FoodShader=preload("res://galley/food.gdshader")
const Fish=preload("res://fishing/fish_model.gd")
var centers:Array[Vector3]=[]
var meals:Array=[]
var batches:Dictionary={}
var flames:Array[MeshInstance3D]=[]
var light:=OmniLight3D.new()
var smoke:=CPUParticles3D.new()
var sound:=AudioStreamPlayer3D.new()
var box:=BoxMesh.new()
var round_bar:=CylinderMesh.new()
var lump:=SphereMesh.new()
var coals:ShaderMaterial
var half_size:=Vector2.ZERO
var heat_time:=0.

func finish(color:String,metal:=0.,ember:=0.) -> ShaderMaterial:
	var m:=ShaderMaterial.new();m.shader=Surface;m.set_shader_parameter("base",Color(color))
	m.set_shader_parameter("metal",metal);m.set_shader_parameter("coal",ember);return m

func piece(mesh:Mesh,pos:Vector3,size:Vector3,m:Material,rot:=Vector3.ZERO):
	if not batches.has(m):
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(m);batches[m]=st
	batches[m].append_from(mesh,0,Transform3D(Basis.from_euler(rot).scaled_local(size),pos))

func setup(count:int):
	round_bar.height=1.;round_bar.top_radius=.5;round_bar.bottom_radius=.5;round_bar.radial_segments=8;round_bar.rings=1
	lump.height=1.;lump.radius=.5;lump.radial_segments=9;lump.rings=4
	var nx:=2 if count==4 else 1
	var nz:=1 if count==1 else 2
	var w:=nx*.38+.09;var d:=nz*.38+.09
	half_size=Vector2((w+.12)*.5,(d+.12)*.5)
	var iron:=finish("#41403a",1.);var feet:=finish("#35352f",1.);var tiles:=finish("#ab8165")
	var ash:=finish("#665c52");coals=finish("#322b26",0.,1.)
	piece(box,Vector3(0,.025,0),Vector3(w+.12,.05,d+.12),iron)
	for ix in nx*2:
		for iz in nz*2:
			var size:=Vector2((w+.08)/(nx*2),(d+.08)/(nz*2))
			piece(box,Vector3(-(w+.08)*.5+(ix+.5)*size.x,.06,-(d+.08)*.5+(iz+.5)*size.y),Vector3(size.x-.005,.045,size.y-.005),tiles)
	piece(box,Vector3(0,.224,0),Vector3(w,.042,d),iron)
	piece(box,Vector3(0,.25,0),Vector3(w-.035,.025,d-.035),ash)
	for sign_at in [-1.,1.]:
		var s:float=sign_at
		piece(box,Vector3(s*w*.5,.285,0),Vector3(.019,.17,d+.025),iron)
		piece(box,Vector3(0,.285,s*d*.5),Vector3(w,.17,.019),iron)
		piece(box,Vector3(s*w*.5,.393,0),Vector3(.025,.018,d+.025),iron)
		piece(box,Vector3(0,.393,s*d*.5),Vector3(w+.025,.018,.025),iron)
		for end_at in [-1.,1.]:
			var z:float=end_at*d*.42
			piece(box,Vector3(s*w*.42,.158,z),Vector3(.037,.16,.041),feet,Vector3(0,0,s*.10))
			piece(lump,Vector3(s*(w*.5+.012),.30,z),Vector3(.015,.029,.029),feet)
	for i in range(1,ceili(d/.037)):
		piece(round_bar,Vector3(0,.391,-d*.5+i*.037),Vector3(.010,w,.010),iron,Vector3(0,0,PI*.5))
	var rng:=RandomNumberGenerator.new();rng.seed=1691
	for i in nx*6:
		for j in nz*6:
			var x:float=(i+.5)/(nx*6)*w-w*.5+rng.randf_range(-.009,.009)
			var z:float=(j+.5)/(nz*6)*d-d*.5+rng.randf_range(-.009,.009)
			piece(lump,Vector3(x,.279+rng.randf_range(0,.027),z),Vector3(rng.randf_range(.063,.096),rng.randf_range(.04,.072),.079),coals,Vector3(.2,rng.randf()*PI,.3))
	for m in batches:
		var n:=MeshInstance3D.new();n.mesh=batches[m].commit();add_child(n)
	batches.clear()
	for j in nz:
		for i in nx:
			var pos:=Vector3((i-(nx-1)*.5)*.38,.403,(j-(nz-1)*.5)*.38)
			centers.append(pos);meals.append({"id":"","model":null,"mat":null})
			var flame:=MeshInstance3D.new();var taper:=CylinderMesh.new()
			taper.top_radius=0.;taper.bottom_radius=.014;taper.height=.054;taper.radial_segments=6;taper.rings=1
			var m:=StandardMaterial3D.new();m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.albedo_color=Color(1.,.41,.085,.52)
			flame.mesh=taper;flame.material_override=m;flame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flame.position=pos+Vector3(-.11,-.055,.08);add_child(flame);flames.append(flame)
	add_child(light);light.position.y=.47;light.light_color=Color("#ffac68");light.omni_range=2.35;light.shadow_enabled=false
	add_child(smoke);smoke.position.y=.42;smoke.amount=10;smoke.lifetime=2.5;smoke.randomness=.7;smoke.local_coords=true;smoke.direction=Vector3.UP;smoke.spread=13.;smoke.initial_velocity_min=.13;smoke.initial_velocity_max=.23
	var quad:=QuadMesh.new();quad.size=Vector2(.25,.25);var vapor:=ShaderMaterial.new();vapor.shader=preload("res://galley/smoke.gdshader");quad.material=vapor;smoke.mesh=quad
	var grad:=Gradient.new();grad.colors=PackedColorArray([Color(1,1,1,0),Color.WHITE,Color(1,1,1,0)]);grad.offsets=PackedFloat32Array([0,.21,1]);smoke.color_ramp=grad
	smoke.emitting=false
	add_child(sound);sound.bus=&"Atlantic Ship & gear local";sound.position.y=.39;sound.unit_size=1.7;sound.max_distance=13.;sound.volume_db=-14.
	var wav:=AudioStreamWAV.load_from_file("res://galley/sizzle.wav")
	wav.loop_mode=AudioStreamWAV.LOOP_FORWARD;wav.loop_end=wav.data.size()/2;sound.stream=wav

func meat(item:Dictionary) -> Dictionary:
	var group:=Node3D.new();var mat:=ShaderMaterial.new();mat.shader=FoodShader
	mat.set_shader_parameter("raw",Color({"Beef":"#944544","Pork":"#cf9785","Vegetables":"#ce9b48"}[item.species]))
	var bits:=3 if item.species=="Vegetables" else 1
	for i in bits:
		var node:=MeshInstance3D.new();node.mesh=lump;node.material_override=mat
		node.scale=Vector3(.087,.067,.081) if bits==3 else Vector3(.23,.047,.14)
		node.position=Vector3((i-1)*.079,.031,.021*sin(i*2.)) if bits==3 else Vector3(0,.023,0)
		node.rotation.y=i*.64+.15;group.add_child(node)
	if bits==1:
		var fat:=MeshInstance3D.new();fat.mesh=lump
		var rim:=ShaderMaterial.new();rim.shader=FoodShader;rim.set_shader_parameter("raw",Color("#e1baa1"))
		fat.material_override=rim;fat.scale=Vector3(.19,.031,.035);fat.position=Vector3(0,.022,.055);group.add_child(fat)
		group.set_meta("fat",rim)
	return {"model":group,"mat":mat}

func render_food(i:int,item:Dictionary,frac:float,pantry):
	var rec:Dictionary=meals[i]
	if rec.id!=str(item.get("id","")):
		if is_instance_valid(rec.model):rec.model.free()
		rec.id=str(item.get("id",""));rec.model=null;rec.mat=null
		if not item.is_empty():
			if pantry.fish(item):
				var f:=Fish.new();var species:String=item.species if Fish.Catalog.SPECIES.has(item.species) else "Atlantic mackerel"
				f.configure(species,clampf(item.cm if item.cm>0 else 26.,15.,35.))
				f.rotation.x=PI*.5;rec.model=f;rec.mat=f.skin
			else:rec.merge(meat(item),true)
			add_child(rec.model);rec.model.position=centers[i]+Vector3.UP*(.022 if pantry.fish(item) else 0.)
	if item.is_empty():return
	rec.mat.set_shader_parameter("doneness" if pantry.fish(item) else "done",frac)
	if rec.model.has_meta("fat"):rec.model.get_meta("fat").set_shader_parameter("done",frac)

func draw(pantry,wind:Vector3,muted:bool,running:bool,night:bool,t:float):
	var cooking:=false
	for i in centers.size():
		var slot:Dictionary=pantry.grates[i]
		var item:Dictionary=slot.input.front() if not slot.input.is_empty() else slot.output.back() if not slot.output.is_empty() else {}
		var active:bool=pantry.fuel_seconds>0. and pantry.can_cook(slot);cooking=cooking or active
		var frac:float=1. if item.get("cooked",false) else float(slot.elapsed)/pantry.duration(item) if not item.is_empty() else 0.
		render_food(i,item,frac,pantry)
		flames[i].visible=pantry.lit
		flames[i].scale.y=.72+.30*sin(t*5.+i)+.19*sin(t*9.6+i*2.)
		flames[i].rotation.z=sin(t*5.7+i)*.14
	light.light_energy=(.58 if cooking else .18)*(1.+.07*sin(t*6.7))
	light.visible=pantry.lit
	smoke.gravity=Vector3.UP*.065+global_basis.inverse()*wind.limit_length(12.)*.067
	smoke.emitting=pantry.lit and running
	coals.set_shader_parameter("glow",(.86+.08*sin(t*2.1)) if pantry.lit else 0.)
	if cooking and running and not muted:
		if not sound.playing:sound.play()
	elif sound.playing:sound.stop()
