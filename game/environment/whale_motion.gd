extends RefCounted
var skin:Array[ShaderMaterial]=[]
var breach:=false
var wash:=ShaderMaterial.new()
var ring:MeshInstance3D
var spray:CPUParticles3D
var elapsed:=0.
var impact:=Vector2.ZERO
func bind(n:Node3D,leap:bool):
	breach=leap;elapsed=0.;skin.clear()
	for m in n.find_children("*","MeshInstance3D",true,false):
		m.extra_cull_margin=4.
		for i in m.mesh.get_surface_count():
			var mat:=ShaderMaterial.new()
			mat.shader=preload("res://environment/whale_skin.gdshader")
			var label:=str(m.name)
			mat.set_shader_parameter("region",1 if label.begins_with("Fluke") else 2 if label.begins_with("Flipper") else 0)
			m.set_surface_override_material(i,mat);skin.append(mat)
	ring=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2(14,12);ring.mesh=plane
	wash.render_priority=1;wash.shader=preload("res://environment/fluke_wash.gdshader");ring.material_override=wash
	n.add_child(ring);ring.top_level=true;ring.hide()
	spray=CPUParticles3D.new();spray.amount=290;spray.lifetime=1.3;spray.one_shot=true;spray.explosiveness=.92
	spray.emitting=false;spray.direction=Vector3.UP;spray.spread=53.
	spray.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX;spray.emission_box_extents=Vector3(1.,.1,1.)
	var drop:=SphereMesh.new();drop.radius=.034;drop.height=.094;drop.radial_segments=5;drop.rings=3;spray.mesh=drop
	var water:=StandardMaterial3D.new()
	water.albedo_color=Color(.83,.90,.98,.58);water.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	water.render_priority=1;water.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;drop.material=water
	n.add_child(spray);spray.top_level=true;spray.local_coords=false
	spray.scale_amount_min=.23;spray.scale_amount_max=1.2
	spray.visibility_aabb=AABB(Vector3(-12,-4,-12),Vector3(24,15,24))
	var puff:=QuadMesh.new()
	puff.size=Vector2.ONE
	mist=MeshInstance3D.new();mist.mesh=puff
	foam.render_priority=1;foam.shader=preload("res://environment/splash.gdshader");mist.material_override=foam
	mist.extra_cull_margin=6.;n.add_child(mist);mist.top_level=true;mist.hide()
	hit=-20.;prev_tip=-10.;prev_back=0.
var mist:MeshInstance3D
var foam:=ShaderMaterial.new()
var magnitude:=0.
var hit:=-20.
var prev_tip:=-10.
var prev_back:=0.
var tip_height:=0.
func travel(t:float)->float:
	# Forward travel eases as the flukes rotate upward for a sounding dive.
	var slow:=maxf(0.,t-20.)
	return t*1.75-1.21*(slow-2.*(1.-exp(-slow*.5)))
func pose(t:float)->Vector3:
	var h:=-5.+4.83*smoothstep(0.,5.4,t)-2.95*smoothstep(6.,11.,t)+3.10*smoothstep(13.4,19.4,t)
	var pitch:=.22*(1.-smoothstep(3.,6.3,t))-.13*smoothstep(6.3,10.,t)+.34*smoothstep(11.4,16.,t)-.28*smoothstep(17.,20.,t)
	h-=12.*pow(smoothstep(19.,33.,t),1.10)
	pitch-=.98*smoothstep(20.,27.,t)
	var roll:=.043*sin(t*.9)+.18*smoothstep(22.,29.,t)
	if breach and t>10.:
		var u:=t-19.
		h=maxf(-9.,2.65-4.905*u*u) if t>16. else lerpf(h,-9.,smoothstep(10.,16.,t))
		pitch=1.17*smoothstep(12.,17.,t)-1.39*smoothstep(18.55,20.45,t)
		roll=1.69*smoothstep(18.05,20.31,t)
	return Vector3(h,pitch,roll)
func update(n:Node3D,t:float,bearing:float,world,clock:float,weather:float):
	var m:=pose(t)
	var xy:=Vector2(n.position.x,n.position.z)
	n.position.y=world.wave(xy,clock,weather)+m.x
	n.rotation=Vector3(m.y,bearing,m.z)
	var fold:=0. if breach else smoothstep(20.,26.,t)
	var flex:=-.32*smoothstep(18.,22.7,t)+.67*smoothstep(22.,26.,t)-.37*smoothstep(26.,29.,t) if not breach else 0.
	var beat:=t*1.21
	for s in skin:
		s.set_shader_parameter("beat",beat);s.set_shader_parameter("fold",fold);s.set_shader_parameter("flex",flex)
	# Match the fluke centre in the deformation shader and sample the sea
	# directly below it. The wash stays at that contact point after the dive.
	var ang:=.21*sin(beat-7.15*.39)*(1.-fold*.8)+flex
	var hinge:=.21*sin(beat-2.95)+.45*fold
	var depth:=6.15-1.3*(1.-cos(hinge))
	var lift:=1.3*sin(hinge)
	var tip:Vector3=n.transform*Vector3(0,lift*cos(ang)+depth*sin(ang),1.-lift*sin(ang)+depth*cos(ang))
	var site:=Vector2(tip.x,tip.z)
	tip_height=tip.y-world.wave(site,clock,weather)
	var touchdown:=t>25. and prev_tip>=0. and tip_height<0. and not breach
	var hard:=breach and t>19. and prev_back>.6 and m.x<=.6
	var back:=elapsed<4.65 and t>=4.65 or not breach and elapsed<18.2 and t>=18.2
	if touchdown or hard or back:
		hit=t;impact=site if touchdown else xy
		magnitude=1. if hard else (.5 if touchdown else .16)
		spray.initial_velocity_min=.9+2.5*magnitude
		spray.initial_velocity_max=1.4+7.8*magnitude
		spray.emission_box_extents=Vector3(.75+1.5*magnitude,.12,.7+magnitude)
		spray.restart()
	prev_tip=tip_height;prev_back=m.x;elapsed=t
	var age:=clampf((t-hit)/4.,0.,1.)
	ring.visible=age<1.
	mist.visible=age<.57
	var pos:Vector3=n.get_parent().to_global(Vector3(impact.x,world.wave(impact,clock,weather)+.075,impact.y))
	ring.global_position=pos;spray.global_position=pos;mist.global_position=pos
	foam.set_shader_parameter("height",.32+4.3*magnitude);foam.set_shader_parameter("age",age/.57)
	wash.set_shader_parameter("strength",.4+.6*magnitude);wash.set_shader_parameter("age",age)
