extends Node3D
const Gear=preload("res://fishing/gear.gd")
var parts:={}
var cord:=ImmediateMesh.new()
var thread:=StandardMaterial3D.new()
var last_lod:=-1
var clips:={}
var phase_time:=0.

func _ready():
	var mesh:=MeshInstance3D.new()
	mesh.mesh=cord;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	thread.albedo_color=Color("#c3bfa3")
	thread.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED

static func object(id:String,tier:int)->Node3D:
	var path:="res://MarineGear/"+id+("" if tier==0 else "_LOD"+str(tier))+".glb"
	return load(path).instantiate()

func part(key:String,id:String,tier:int)->Node3D:
	if id.is_empty():return null
	var tag:=id+str(tier)
	if parts.has(key) and parts[key].get_meta("type")!=tag:
		parts[key].queue_free();parts.erase(key);clips.erase(key)
	if not parts.has(key):
		var model:=object(id,tier);model.set_meta("type",tag)
		add_child(model);parts[key]=model
		var anim=model.find_children("*","AnimationPlayer",true,false)
		var sk=model.find_children("*","Skeleton3D",true,false)
		if not sk.is_empty():model.set_meta("skeleton",sk.front())
		if not anim.is_empty():
			clips[key]=anim.front()
			clips[key].callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	parts[key].show()
	return parts[key]

func sample(key:String,clip:String,u:float):
	if not clips.has(key):return
	var player:AnimationPlayer=clips[key]
	if not player.has_animation(clip):return
	if player.current_animation!=clip:player.play(clip)
	player.seek(clampf(u,0.,.9999)*player.current_animation_length,true)
	player.advance(0.)

func joint(node:Node3D,key:String)->Vector3:
	if node.has_meta("skeleton"):
		var sk:Skeleton3D=node.get_meta("skeleton")
		var idx:=sk.find_bone(key)
		if idx>=0:return sk.to_global(sk.get_bone_global_pose(idx).origin)
	var marker=node.find_child(key,true,false)
	return marker.global_position if marker else node.global_position

func lod(distance:float)->int:
	if last_lod<0:last_lod=0
	if distance>13.:last_lod=2
	elif distance<3.2:last_lod=0
	elif distance>4.2 and distance<11.:last_lod=1
	return last_lod

func paint(g,s:Dictionary,seat:Node3D,t:float,held:bool):
	for n in parts.values():n.hide()
	var r:Dictionary=s.cast
	var phase:String=r.get("phase","idle")
	var a=g.angling
	var u:float=clampf(r.get("age",0.)/a.sim.flight,0.,1.)
	var snap:float=sin(u*PI*2.)*(1.-u)*.78 if phase=="cast" else 0.
	var dist:float=0. if held else g.eye.global_position.distance_to(seat.global_position)
	if dist>70.:hide();return
	show()
	var pole:=part("rod",s.rod,lod(dist))
	if held:
		var pitch:float=-1.13+snap+(.24 if a.lifting else 0.)+maxf(0.,a.charging)*.27
		pole.global_transform=g.eye.global_transform*Transform3D(Basis.from_euler(Vector3(pitch,-a.direction*.16,-.14)),Vector3(.26,-.36,-.42))
	else:pole.global_transform=seat.global_transform
	var load_amt:float=r.get("tension",0.)*.01
	if phase=="nibble":load_amt=.16+.12*sin(t*13.)
	if phase=="bite":load_amt=.58+.23*sin(t*9.)
	if phase=="fight":load_amt=maxf(.22+.15*sin(t*6.),load_amt)
	if held and a.pulling:phase_time+=g.get_process_delta_time()*s.speed*(1.8 if a.fast else .85)
	sample("rod","Retrieve",fmod(phase_time,1.))
	sample("rod","Load_Deep",load_amt*.5)
	var start:=joint(pole,"LineOut")
	var end:=start-Vector3.UP*.38
	var origin:Vector3=g.eye.global_position
	if phase not in ["idle","landed"]:
		var at:Vector2=r.float_at
		end=Vector3(at.x,g.ocean.wave(at,t,g.storm)+.036,at.y)-g.chart_origin
		if phase=="cast":end=start.lerp(end,u)+Vector3.UP*sin(PI*u)*1.65
		elif phase=="nibble":end.y+=sin(t*13.)*.05-.036
		elif phase=="bite":end.y-=.2
		elif phase=="landing":end=end.lerp(g.eye.to_global(Vector3(-.08,-.16,-1.04)),smoothstep(0.,1.4,r.age))
		elif s.method!=0 and phase=="waiting":end.y-=r.get("depth",.1)
	if phase=="landed":end=g.eye.to_global(Vector3(-.08,-.12,-1.08))
	var distance:=origin.distance_to(end)
	var tier:=2 if distance>6. else 1 if distance>2. else 0
	if phase in ["fight","landing","landed"] and distance<36.:
		var f:Dictionary=Gear.D.data.species[r.species]
		var fish:=part("fish",f.id,tier)
		fish.scale=Vector3.ONE*float(r.cm)/100./float(f.length)
		fish.rotation=Vector3(-PI*.5 if "halibut" in r.species else .0,g.eye.global_rotation.y,.6 if phase!="fight" else -.14)
		var clip:="Land" if phase!="fight" else "Surface" if r.progress>75. else "Struggle" if load_amt>.55 else "Hooked"
		sample("fish",clip,minf(r.age*.5,.998) if clip=="Land" else fmod(t/2.5,1.))
		fish.global_position=end
		fish.global_position+=end-joint(fish,"HookPoint")
	elif distance<40.:
		if s.method==0 and s.float!="":
			var bob:=part("float",s.float,tier)
			bob.global_position=end;bob.rotation.z=.14*sin(t*3.)+load_amt
		if distance<7.:
			for slot in ["leader","swivel","sinker","hook","bait"]:
				if s[slot]=="" or (slot=="sinker" and s.method!=1):continue
				var component:=part(slot,s[slot],tier)
				var offset:float={"leader":0.,"swivel":.21,"sinker":.15,"hook":.32,"bait":.337}[slot]
				component.global_position=end-Vector3.UP*offset
				if slot=="bait":
					if Gear.fitted("bait",s.bait):sample("bait","Troll" if s.method==3 else "Retrieve" if a.pulling else "Sink",fmod(t,1.))
					else:
						var pin:="TailPin" if s.bait=="WholeShrimp" else "Bridle" if s.bait in ["Ballyhoo","FlyingFish","AtlanticHerring","EuropeanPilchard"] else "BaitPin"
						component.global_position+=end-Vector3.UP*.337-joint(component,pin)
	cord.clear_surfaces()
	cord.surface_begin(Mesh.PRIMITIVE_LINE_STRIP,thread)
	for j in 13:
		var k:=j/12.
		cord.surface_add_vertex(to_local(start.lerp(end,k)-Vector3.UP*sin(PI*k)*(.035+.21*(1.-load_amt))))
	cord.surface_end()
