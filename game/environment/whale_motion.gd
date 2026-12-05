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
		var body:Transform3D=n.global_transform.affine_inverse()*m.global_transform
		m.extra_cull_margin=2.5
		for i in m.mesh.get_surface_count():
			var src:Material=m.get_active_material(i)
			var mat:=ShaderMaterial.new()
			mat.shader=preload("res://environment/whale_skin.gdshader")
			mat.set_shader_parameter("body",body);mat.set_shader_parameter("part",body.affine_inverse())
			if src is BaseMaterial3D:
				mat.set_shader_parameter("tint",src.albedo_color)
				if src.albedo_texture:mat.set_shader_parameter("markings",src.albedo_texture)
			m.set_surface_override_material(i,mat);skin.append(mat)
	ring=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2(14,12);ring.mesh=plane
	wash.shader=preload("res://environment/fluke_wash.gdshader");ring.material_override=wash
	n.add_child(ring);ring.top_level=true;ring.hide()
	spray=CPUParticles3D.new();spray.amount=96;spray.lifetime=1.3;spray.one_shot=true;spray.explosiveness=.92
	spray.emitting=false;spray.direction=Vector3.UP;spray.spread=53.
	spray.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX;spray.emission_box_extents=Vector3(1.,.1,1.)
	var drop:=SphereMesh.new();drop.radius=.045;drop.height=.16;drop.radial_segments=5;drop.rings=3;spray.mesh=drop
	n.add_child(spray);spray.top_level=true;spray.local_coords=true
func pose(t:float)->Vector3:
	# Surface twice, then pitch the head below the surface before the flukes follow.
	var h:=-5.8+5.02*smoothstep(0.,5.,t)-2.3*smoothstep(6.,11.,t)+2.15*smoothstep(14.,20.,t)-9.*smoothstep(22.,35.,t)
	var pitch:=.19*(1.-smoothstep(2.,6.,t))-.14*smoothstep(6.,9.,t)+.29*smoothstep(11.,17.,t)-.88*smoothstep(19.,27.,t)
	var roll:=.04*sin(t*.74)
	if breach and t>10.:
		var u:=t-19.
		h=maxf(-9.,2.85-4.905*u*u) if t>16. else lerpf(h,-9.,smoothstep(10.,16.,t))
		pitch=1.10*smoothstep(12.,17.,t)-1.28*smoothstep(18.6,20.7,t)
		roll=1.62*smoothstep(18.4,20.2,t)
	return Vector3(h,pitch,roll)
func update(n:Node3D,t:float,bearing:float,world,clock:float,weather:float):
	var motion:=pose(t)
	var xy:=Vector2(n.position.x,n.position.z)
	n.position.y=world.wave(xy,clock,weather)+motion.x
	n.rotation=Vector3(motion.y,bearing,motion.z)
	for s in skin:
		s.set_shader_parameter("beat",t*1.52);s.set_shader_parameter("arch",smoothstep(20.,25.,t))
	var hit:=4.2 if t<15. else (19.83 if breach else (19. if t<26. else 28.))
	var hard:=breach and hit>15.
	if elapsed<hit and t>=hit:
		impact=xy
		spray.initial_velocity_min=3. if hard else .8
		spray.initial_velocity_max=7. if hard else 2.2
		spray.restart()
	elapsed=t
	var age:=clampf((t-hit)/4.,0.,1.)
	ring.visible=t>=hit and age<1.
	var pos:Vector3=n.get_parent().to_global(Vector3(impact.x,world.wave(impact,clock,weather)+.07,impact.y))
	ring.global_position=pos;spray.global_position=pos
	wash.set_shader_parameter("strength",.85 if hard else .40);wash.set_shader_parameter("age",age)
