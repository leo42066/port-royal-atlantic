extends Node3D

const BIRDS={"gull":preload("res://environment/gull.glb"),"pigeon":preload("res://environment/pigeon.glb"),"crow":preload("res://environment/crow.glb")}
const DOLPHIN=preload("res://environment/dolphin.glb")
const WHALE=preload("res://environment/humpback.tscn")
var whale_motion=preload("res://environment/whale_motion.gd").new()
const STATION=preload("res://environment/boston-light.glb")
const LIGHT_SITE=Vector2(11268.,-58752.)
var beacon:Node3D
var lantern:MeshInstance3D
var range_glow:Sprite3D
var spout:=MeshInstance3D.new()
var vapor:=ShaderMaterial.new()
var candle_light:OmniLight3D
var glow_material:=StandardMaterial3D.new()
var birds:Array[Dictionary]=[]
var resident_port:=-1
var marine:Array[Node3D]=[]
var sea_kind:=""
var elapsed_at_sea:=0.
var next_dolphins:=184.
var next_whale:=936.
var encounter_age:=0.
var origin:=Vector2.ZERO
var course:=Vector2.RIGHT
var last_t:=-INF
var bell_gain:=.8
var running:=false
var quiet:=false
var bus:StringName
var voices:Array[AudioStreamPlayer3D]=[]
var sample_cache:Dictionary={}
var rng:=RandomNumberGenerator.new()
var acoustic_t:=0.
var next_bird:=7.
var last_gull_clip:=-1
var next_work:=13.
var next_rig:=17.
var next_hull:=19.
var deck_last:=Vector2.INF
var deck_pace:=0.
var last_step:=Vector3.INF
var step_distance:=0.
var audible_events:=0

var resident:Node3D
func setup(atlas,weather_bus:StringName):
	resident=WHALE.instantiate()
	add_child(resident)
	whale_motion.bind(resident,false)
	resident.hide()
	resident.process_mode=PROCESS_MODE_DISABLED
	rng.seed=16911716;bus=weather_bus
	var quad:=QuadMesh.new();quad.size=Vector2.ONE
	vapor.shader=preload("res://environment/breath.gdshader");spout.mesh=quad;spout.material_override=vapor;spout.extra_cull_margin=3.
	spout.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(spout);spout.hide()
	for n in 12:
		var voice:=AudioStreamPlayer3D.new()
		voice.attenuation_filter_cutoff_hz=7000.;add_child(voice);voices.append(voice)
	beacon=STATION.instantiate();add_child(beacon)
	preload("res://environment/surface.gd").dress(beacon)
	beacon.position=Vector3(LIGHT_SITE.x,atlas.height_at(LIGHT_SITE),LIGHT_SITE.y)
	var room:=beacon.find_child("Fabric",true,false) as MeshInstance3D
	# The lantern room has real glazing; the cottages use the same glass.
	if room:
		for i in room.mesh.get_surface_count():
			var mat=room.mesh.surface_get_material(i)
			if mat and mat.resource_name.to_lower()=="window":
				var glaze:=ShaderMaterial.new();glaze.shader=preload("res://environment/beacon-glass.gdshader");room.set_surface_override_material(i,glaze)
	lantern=MeshInstance3D.new();var cluster:=SphereMesh.new();cluster.radius=.28;cluster.height=.62;cluster.radial_segments=16;cluster.rings=8
	glow_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;glow_material.albedo_color=Color("#ffd99e")
	cluster.material=glow_material;lantern.mesh=cluster;beacon.add_child(lantern);lantern.position=Vector3.UP*16.
	candle_light=OmniLight3D.new();beacon.add_child(candle_light);candle_light.position=lantern.position
	candle_light.light_color=Color("#ffc684");candle_light.omni_range=7.;candle_light.light_energy=.9
	var image:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var r:=Vector2(x-15.5,y-15.5).length()/15.5
			image.set_pixel(x,y,Color(1.,.74,.40,exp(-r*r*12.)*(1.-smoothstep(.65,1.,r))))
	range_glow=Sprite3D.new();range_glow.texture=ImageTexture.create_from_image(image);range_glow.billboard=BaseMaterial3D.BILLBOARD_ENABLED;range_glow.shaded=false
	range_glow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;beacon.add_child(range_glow);range_glow.position=Vector3.UP*16.3
	var pier_mat:=StandardMaterial3D.new();pier_mat.albedo_texture=preload("res://assets/wood.jpg");pier_mat.albedo_color=Color("#8d7861")
	for j in 22:timber(Vector3(8.5+j*1.41,1.27-beacon.position.y,5.0),Vector3(1.40,.19,2.36),pier_mat)
	for j in range(0,22,3):
		for side in [-1.,1.]:timber(Vector3(8.5+j*1.41,-1.14-beacon.position.y,5.+side*.92),Vector3(.24,5.24,.25),pier_mat)

func timber(at:Vector3,size:Vector3,mat:Material):
	var node:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=size;box.material=mat;node.mesh=box;beacon.add_child(node);node.position=at

const WORKING_TIMBER = {
	"hull0": preload("res://environment/wood/hull0.res"),
	"hull1": preload("res://environment/wood/hull1.res"),
	"rig0": preload("res://environment/wood/rig0.res"),
	"rig1": preload("res://environment/wood/rig1.res"),
}

func cue(key:String,at:Vector3,gain:float,reach:float,local:=false):
	if quiet or not running:return
	if not sample_cache.has(key):
		if WORKING_TIMBER.has(key):
			sample_cache[key] = WORKING_TIMBER[key]
		else:
			sample_cache[key] = load("res://environment/sounds/"+key+".wav")
	for v in voices:
		if v.playing:continue
		v.stream=sample_cache[key];v.global_position=at+global_position;v.unit_size=minf(10.,reach*.22);v.max_distance=reach;v.volume_linear=gain
		var channel:="Ship & gear"
		if key.begins_with("gull") or key.begins_with("crow") or key.begins_with("pigeon"):channel="Birds"
		elif key=="blow0":channel="Ocean & surf"
		v.bus=StringName("Atlantic "+channel+(" local" if local else " outside"))
		v.play();audible_events+=1;return

func roof_perch(h, building:String, fraction:float) -> Vector3:
	for row in h.plan.buildings:
		if row[0]!=building:continue
		var mesh:Mesh=h.mesh_for(building)
		var bounds:=mesh.get_aabb()
		var point:=bounds.get_center()
		point.z+=fraction*bounds.size.z
		point.x+=.035*bounds.size.x
		var above:=Vector3(point.x,bounds.end.y+1.,point.z)
		var below:=Vector3(point.x,bounds.position.y-1.,point.z)
		var surface:Vector3=below
		var faces:=mesh.get_faces()
		for j in range(0,faces.size(),3):
			var hit=Geometry3D.segment_intersects_triangle(above,below,faces[j],faces[j+1],faces[j+2])
			if hit!=null and hit.y>surface.y:surface=hit
		if surface.y<=below.y:continue
		var basis:=Basis(Vector3.UP,-row[3]).scaled_local(Vector3(row[4],row[6],row[5]))
		return h.transform * (basis*surface+Vector3(row[1],row[7],row[2]))
	return h.transform * (Vector3(-4.75,1.4425,8.))

const GULL_NEAR = preload("res://environment/gull-near.scn")
const GULL_FAR = preload("res://environment/gull-far.scn")
var gull_meshes: Array = []

func cache_gull_meshes():
	if not gull_meshes.is_empty(): return
	for scene in [GULL_NEAR,BIRDS["gull"],GULL_FAR]:
		var bird=scene.instantiate()
		var parts:Dictionary={}
		for mesh:MeshInstance3D in bird.find_children("*","MeshInstance3D",true,false):
			parts[str(mesh.name)]=mesh.mesh
		gull_meshes.append(parts)
		bird.free()

func update_gull_detail(b: Dictionary, observer: Vector3, zoom_factor: float):
	if not observer.is_finite():return
	var dist:float=(b.node.global_position-global_position).distance_to(observer)*zoom_factor
	var current:int=b.get("lod",1)
	var next:=current
	if dist<(10. if current==0 else 8.):next=0
	elif dist>(45. if current==2 else 52.):next=2
	else: next=1
	if current==next:return
	for part:MeshInstance3D in b.mesh_parts:
		if gull_meshes[next].has(str(part.name)):part.mesh=gull_meshes[next][str(part.name)]
	b["lod"]=next

func select_birds(h):
	cache_gull_meshes()
	for b in birds:b.node.queue_free()
	birds.clear();resident_port=h.id if h else -1
	if not h:return
	var types=["gull","gull","gull","pigeon","pigeon"]
	if h.id in [0,1,2,3,4,10,11,12,13,14,15,16]:types.append("crow")
	for i in types.size():
		var kind:String=types[i]
		var n:Node3D=BIRDS[kind].instantiate()
		add_child(n)
		var perches:Array[Vector3]=[]
		if kind=="gull":
			perches=[h.transform * (Vector3(-5.08,1.4425,-10.+i*9.7)),h.transform * (Vector3(-float(h.plan.L)-4.1,1.437,25.-i*18.))]
		else:
			var roofs:=["shop","office","receiving","yard"]
			perches=[roof_perch(h,roofs[i-3],-.19+i*.024),roof_perch(h,roofs[(i-1)%4],.21-i*.022)]
			if kind=="pigeon":n.scale=Vector3.ONE*.76
		birds.append({"node":n,"left":n.find_child("WingL",true,false),"right":n.find_child("WingR",true,false),
			"head":n.find_child("Head",true,false),"feet":n.find_child("Feet",true,false),"kind":kind,"perches":perches,"phase":i*12.8+h.id*2.71,
			"mesh_parts":n.find_children("*","MeshInstance3D",true,false),"age":fposmod(i*12.8+h.id*2.71,80.),"clock":NAN,"facing":false,"airborne":false,"settle":1.})

func animate_birds(h,t:float,day:float,wet:float,observer:=Vector3.INF):
	for b in birds:
		var n:Node3D=b.node
		var gull:bool=b.kind=="gull"
		if gull:
			var camera:=get_viewport().get_camera_3d()
			var zoom:=tan(deg_to_rad(camera.fov*.5))/tan(deg_to_rad(36.5)) if camera else 1.
			update_gull_detail(b,observer,zoom)
		var duration:=43. if gull else 62.
		var rest:=.30 if gull else .70
		var dt:=0. if is_nan(b.clock) else clampf(t-float(b.clock),0.,1.)
		b.clock=t
		var sheltered:=day<-.11 or wet>.84
		var was_resting:=fposmod(b.age,duration)<duration*rest
		if was_resting and b.facing and b.settle>.8 and dt>0. and observer.distance_squared_to(n.global_position-global_position+Vector3.UP*.20)<7.84:
			b.age=float(floori(b.age/duration))*duration+duration*rest+dt
		elif not (sheltered and was_resting):b.age+=dt
		var cycle:=floori(b.age/duration)
		var k:=clampf((fposmod(b.age,duration)/duration-rest)/(1.-rest),0.,1.)
		var a:Vector3=b.perches[posmod(cycle,2)]
		var end:Vector3=b.perches[posmod(cycle+1,2)]
		var away:Vector3=h.global_basis.x*(35. if gull else -9.)
		var side:Vector3=h.global_basis.z*(11.+8.*sin(cycle*.91+b.phase))
		var c:=a+away+Vector3.UP*(13. if gull else 8.)+side
		var d:=end+away*.7+Vector3.UP*(10. if gull else 7.)-side
		# Ease feet off the planks and back onto the actual landing surface.
		var ramp:=.045
		var u:float=(k-ramp*.5)/(1.-ramp)
		if k<ramp:u=k*k/(2.*ramp*(1.-ramp))
		elif k>1.-ramp:u=1.-pow(1.-k,2.)/(2.*ramp*(1.-ramp))
		n.global_position=a.bezier_interpolate(c,d,end,u)+global_position
		var tangent:=a.bezier_derivative(c,d,end,u)
		var yaw:=atan2(-tangent.x,-tangent.z)
		if not b.facing:n.rotation.y=yaw
		elif k>0.:n.rotation.y=rotate_toward(n.rotation.y,yaw,dt*2.5)
		b.facing=true
		var flying:=k>0.
		if b.airborne and not flying:b.settle=0.
		elif not flying:b.settle=minf(1.,b.settle+dt)
		b.airborne=flying
		var gather:=smoothstep(.08,.72,b.settle) if not flying else 0.
		var spread:=smoothstep(0.,.032,k) if flying else 1.-gather
		var approach:=smoothstep(.93,.985,k) if flying else 1.-gather
		var glide:=smoothstep(.18,.28,k)*(1.-smoothstep(.69,.80,k)) if gull else 0.
		var bank:=.16*sin(u*TAU)*spread
		n.rotation.z=bank
		n.rotation.x=.17*approach*(1.-smoothstep(.977,1.,k)) if flying else 0.
		var fold:=1.-spread
		b.left.set_blend_shape_value(0,fold);b.right.set_blend_shape_value(0,fold)
		var scan:=sin(t*.91+b.phase+.8*sin(t*.42+b.phase))
		b.head.rotation.y=scan*(fold*.56+spread*.07)
		b.head.rotation.x=fold*(.09*sin(t*1.34+b.phase)+.095*pow(maxf(0.,scan),4.))
		var flex:=.065*sin(t*2.31+b.phase)+.047*cos(t*1.36)
		var flap:=spread*(.08+flex*glide+sin(b.age*(8.9 if gull else 17.2))*.53*(1.-glide))
		flap=lerpf(flap,.48*spread,approach)
		b.left.rotation.z=-flap;b.right.rotation.z=flap
		b.feet.rotation.x=-1.26*smoothstep(.02,.10,k)*(1.-smoothstep(.91,.977,k))

func clear_marine():
	for n in marine:
		if n==resident:
			whale_motion.ring.hide();whale_motion.mist.hide()
			whale_motion.spray.emitting=false
			n.hide();n.process_mode=PROCESS_MODE_DISABLED
		else:n.queue_free()
	marine.clear();spout.hide();sea_kind="";encounter_age=0.

func begin_encounter(atlas,where:Vector2,forward:Vector2,whale:bool)->bool:
	var side:=forward.orthogonal()*(1. if rng.randf()>.5 else -1.)
	var anchor:=where+forward*(64. if whale else 73.)+side*(27. if whale else 36.)
	var direction:Vector2=(forward*.87+side*.49).normalized() if whale else (forward*.72-side*.67).normalized()
	# The entire surfacing track must have water under it.
	for j in range(0,151,10):
		if atlas.height_at(anchor+direction*j)> (-11. if whale else -6.):return false
	clear_marine();sea_kind="whale" if whale else "dolphin";origin=anchor;course=direction
	var count:=1 if whale else rng.randi_range(2,4)
	for i in count:
		var animal:Node3D=resident if whale else DOLPHIN.instantiate()
		if whale:
			animal.process_mode=PROCESS_MODE_INHERIT;animal.show()
		else:add_child(animal)
		animal.position=Vector3(anchor.x,-6.,anchor.y);marine.append(animal)
		if whale:
			whale_motion.breach=rng.randf()<.10
			whale_motion.elapsed=0.;whale_motion.hit=-20.;whale_motion.prev_tip=-10.;whale_motion.prev_back=0.;whale_motion.magnitude=0.
	return true

func animate_sea(atlas,dt:float,where:Vector2,heading:float,sailing:bool,harbor_dist:float,weather:float,t:float,world):
	if not sailing or harbor_dist<850.:
		if not marine.is_empty():clear_marine()
		return
	if weather<.84 and atlas.height_at(where)<-6.:
		elapsed_at_sea+=dt
		var whale:=elapsed_at_sea>=next_whale and harbor_dist>2100.
		if sea_kind=="" and (whale or elapsed_at_sea>=next_dolphins):
			var ok:=begin_encounter(atlas,where,Vector2(sin(heading),-cos(heading)),whale)
			if whale:next_whale=elapsed_at_sea+(rng.randf_range(900.,1720.) if ok else 40.)
			else:next_dolphins=elapsed_at_sea+(rng.randf_range(220.,470.) if ok else 32.)
	if sea_kind=="":return
	encounter_age+=dt
	var whale:=sea_kind=="whale"
	var life:=38. if whale else 32.
	if encounter_age>life:clear_marine();return
	for i in marine.size():
		var n:=marine[i];var delay:=float(i)*.69
		var u:=maxf(encounter_age-delay,0.)
		var phase:=u*(.38 if whale else 1.36)
		var p:=origin+course*(whale_motion.travel(u) if whale else u*3.6)+course.orthogonal()*(i*2.1)+course*(delay*1.4)
		var gate:=smoothstep(.0,4.5,u)*(1.-smoothstep(life-5.,life,u))
		var y:=lerpf(-5.4,(-.95+.43*sin(phase)) if whale else (-.38+.66*sin(phase)),gate)
		if not whale:
			var seed_phase:=float(i)*2.399+origin.x*.017+origin.y*.019
			phase=u*(1.19+.22*cos(seed_phase))+seed_phase+1.05*sin(.39*u+seed_phase)
			p+=course*(.19*u*sin(seed_phase)+1.6*sin(seed_phase+.31*u))+course.orthogonal()*(.61*cos(.46*u+seed_phase))
			gate*=1.-smoothstep(life-4.,life,encounter_age)
			y=lerpf(-5.4,-.67+.24*cos(seed_phase)+(.89+.30*sin(.45*u+seed_phase))*sin(phase),gate)
		n.position=Vector3(p.x,world.wave(p,t,weather)+y,p.y)
		n.rotation=Vector3((.065 if whale else .22)*cos(phase)*gate,atan2(-course.x,-course.y),.035*sin(phase*.5))
		var tail:=n.find_child("Flukes",true,false) as Node3D
		if tail and not whale:tail.rotation.x=.026*sin(phase+.5)
		if whale:
			whale_motion.update(n,u,atan2(-course.x,-course.y),world,t,weather)
			var breath:=u-(18.5 if u>15. and not whale_motion.breach else 4.8)
			spout.visible=breath>0. and breath<1.65
			if spout.visible:
				spout.global_position=n.to_global(Vector3(0,1.28,-3.03))+Vector3(sin(world.wind_bearing),0,-cos(world.wind_bearing))*(-.21*breath*breath)
				vapor.set_shader_parameter("age",breath/1.65)
			if encounter_age-dt<4.8 and encounter_age>=4.8:cue("blow0",n.position,.60,190.)

func reset_visit():
	last_t=-INF;clear_marine();last_step=Vector3.INF;deck_last=Vector2.INF;step_distance=0.;deck_pace=0.;elapsed_at_sea=0.;next_dolphins=184.;next_whale=936.
	for v in voices:v.stop()

func update(world,t:float,delta:float,eye:Vector3,heading:float,sailing:bool,inside:bool,wet:float,solar:float,muted:bool):
	var p:=Vector2(eye.x,eye.z)
	var near_id:int=world.atlas.nearest(p)
	var distance:float=p.distance_to(world.atlas.ports[near_id].p)
	var h=world.harbors.get(near_id)
	var wanted:int=near_id if h and distance<650. else -1
	if wanted!=resident_port:select_birds(h if wanted>=0 else null)
	if h and resident_port==near_id:animate_birds(h,t,solar,wet,eye)
	var dist_light:=p.distance_to(LIGHT_SITE)
	beacon.visible=dist_light<5700.
	var dusk:=1.-smoothstep(-.12,.06,solar)
	lantern.visible=dusk>.06;candle_light.visible=lantern.visible and dist_light<110.
	range_glow.visible=dusk>.06 and dist_light>48.
	range_glow.pixel_size=clampf(dist_light*.00067,.065,2.65)
	var wick:Vector3=beacon.position+Vector3.UP*16.04
	range_glow.global_position=global_position+wick+(eye-wick).normalized()*1.64
	range_glow.modulate.a=dusk*smoothstep(48.,95.,dist_light)*(1.-smoothstep(3200.,5550.,dist_light))*(1.-wet*.76)
	quiet=muted
	var dt:=clampf(t-last_t,0.,1.) if running else 0.
	if muted or not running:
		for v in voices:
			if v.playing:v.stop()
	for harbor in world.harbors.values():
		if harbor.bell_tower:
			var offset:float=50976.+5.*3600.+float(world.surface_weather.chart.anchors[harbor.id][4])*240.
			harbor.bell_tower.tick(t,running and harbor.position.distance_to(eye)<1470.,0. if muted else bell_gain, &"Atlantic Church bells outside",solar,offset)
	if t<last_t or t-last_t>4.:last_step=Vector3.INF;step_distance=0.
	last_t=t
	if not running:return
	animate_sea(world.atlas,dt,p,heading,sailing,distance,wet,t,world)
	acoustic_t+=dt
	if acoustic_t>=next_bird:
		next_bird=acoustic_t+rng.randf_range(9.,26.)
		if birds.size() and solar>.02 and wet<.66:
			var b=birds[rng.randi_range(0,birds.size()-1)]
			if b.kind=="gull":
				last_gull_clip=posmod(last_gull_clip+1+rng.randi_range(0,3),5)
				cue("gull"+str(last_gull_clip),(b.node.global_position-global_position),.43,100.)
			else:cue(b.kind+str(rng.randi_range(0,1)),(b.node.global_position-global_position),.30,75.)
	if acoustic_t>=next_work:
		next_work=acoustic_t+rng.randf_range(13.,30.)
		if h and distance<230. and solar>.1:
			var x:Vector2=h.service("yard")
			cue("hammer"+str(rng.randi_range(0,1)),h.transform * (Vector3(x.x,2.6,x.y)),.40,78.)
	if acoustic_t>=next_hull:
		next_hull=acoustic_t+rng.randf_range(17.,42.)
		if sailing:cue("hull"+str(rng.randi_range(0,1)),eye+Vector3(1,-1.,-.8),.115 if inside else .063,12.,inside)
	if acoustic_t>=next_rig:
		next_rig=acoustic_t+rng.randf_range(11.,26.)
		if sailing and not inside:cue("rig"+str(rng.randi_range(0,1)),eye+Vector3(1.,2.,.5),.08+.05*wet,14.)
	if h and not sailing and last_step.is_finite():
		var d:=Vector2(eye.x-last_step.x,eye.z-last_step.z).length()
		if d<2.8:step_distance+=d
		if step_distance>=.85:
			step_distance=fmod(step_distance,.85)
			var lp:Vector2=world.atlas.local_at(h.id,p)
			var material:="timber" if inside or h.on_pier(lp) else "cobble" if h.on_apron(lp) else "earth"
			cue(material+str(rng.randi_range(0,1)),eye-Vector3.UP*1.5,.19,11.,true)
	last_step=eye

func deck_steps(at:Vector2,eye:Vector3,walking:bool):
	if not running or not walking:
		deck_last=Vector2.INF;deck_pace=0.;return
	if deck_last.is_finite():
		var dist:=deck_last.distance_to(at)
		if dist<2.8:deck_pace+=dist
		if deck_pace>=.85:
			deck_pace=fmod(deck_pace,.85)
			cue("timber"+str(rng.randi_range(0,1)),eye-Vector3.UP*1.45,.19,10.,true)
	deck_last=at
