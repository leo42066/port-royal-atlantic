extends Node3D
const Gear=preload("res://fishing/gear.gd")
var parts:={}
var cord:=ImmediateMesh.new()
var thread:=StandardMaterial3D.new()
var last_lod:=-1
var clips:={}
var phase_time:=0.
var float_wave:=0.
var float_dip:=0.
var float_tilt:=0.
var hands
const Stream=preload("res://fishing/stream.gd")
const Grip=preload("res://fishing/grip.gd")

func wind(dt:float,speed:int,fast:bool):
	phase_time=fposmod(phase_time+dt*speed*(1.65 if fast else .82),1.)

# Load_Deep also keys the handle at rest. Layer just the authored mechanical
# rotations after the bend track so neither animation resets the other.
func reel(pole:Node3D):
	if not pole.has_meta("skeleton") or not clips.has("rod"):return
	var sk:Skeleton3D=pole.get_meta("skeleton")
	if not pole.has_meta("crank"):
		var curves:={}
		var anim:Animation=clips.rod.get_animation("Retrieve")
		for i in anim.get_track_count():
			var key:=anim.track_get_path(i).get_concatenated_subnames()
			if key in [&"ReelAxis",&"Knob"]:curves[sk.find_bone(key)]=i
		pole.set_meta("crank",curves);pole.set_meta("retrieve",anim)
	var pose:Animation=pole.get_meta("retrieve")
	var tracks:Dictionary=pole.get_meta("crank")
	for idx in tracks:
		if idx>=0:sk.set_bone_pose_rotation(idx,pose.rotation_track_interpolate(tracks[idx],phase_time*pose.length))


func _ready():
	var mesh:=MeshInstance3D.new()
	mesh.mesh=cord;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	thread.albedo_color=Color("#c3bfa3")
	thread.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED

static func object(id:String,tier:int)->Node3D:
	return load(Stream.path(id,tier)).instantiate()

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
	var flight:Dictionary=r.get("flight",{})
	var u:float=clampf(r.get("age",0.)/flight.get("time",a.sim.flight),0.,1.)
	var power:float=clampf(a.charging/a.Cast.CHARGE,0.,1.) if held else 0.
	var snap:float=0.
	if phase=="cast":
		var swing:=clampf(float(r.age)/.38,0.,1.)
		snap=(.51*(1.-smoothstep(0.,.46,swing))-.28*sin(PI*swing))*(.32+.68*float(flight.get("power",.5)))
	var dist:float=0. if held else g.eye.global_position.distance_to(seat.global_position)
	if dist>70.:hide();return
	show()
	var pole:=part("rod",s.rod,lod(dist))
	if held:
		var pitch:float=-1.19+snap+(.24 if a.lifting else 0.)+power*.51
		pole.global_transform=g.eye.global_transform*Transform3D(Basis.from_euler(Vector3(pitch,.06-a.direction*.16,.06))*Basis(Vector3.UP,-.91),Vector3(.138,-.255,-.203))
	else:pole.global_transform=seat.global_transform
	var load_amt:float=r.get("tension",0.)*.01
	if phase=="idle":load_amt=power*.7
	if phase=="cast":load_amt=flight.get("power",.5)*(.7+.26*sin(r.age*28.))*(1.-smoothstep(.07,.37,r.age))
	if phase=="nibble":load_amt=.16+.12*sin(t*13.)
	if phase=="bite":load_amt=.58+.23*sin(t*9.)
	if phase=="fight":load_amt=maxf(.22+.15*sin(t*6.),load_amt)
	sample("rod","Load_Deep",load_amt*.5)
	if hands:hands.visible=held
	if held:
		reel(pole)
		if not hands:
			hands=Grip.new();add_child(hands)
		hands.pose(g.eye,pole,joint(pole,"GripForward"),joint(pole,"Knob"))
	var start:=joint(pole,"LineOut")
	var end:=start-Vector3.UP*.38
	var origin:Vector3=g.eye.global_position
	var hanging:=phase in ["landing","landed"]
	var rise:=smoothstep(0.,1.25,r.get("age",0.)) if phase=="landing" else 1. if phase=="landed" else 0.
	float_dip=0.;float_tilt=.14*sin(t*3.)
	if phase!="idle":
		var at:Vector2=r.get("float_at",Vector2.ZERO)
		float_wave=g.ocean.wave(at,t,g.storm)
		end=Vector3(at.x,float_wave+.036,at.y)-g.chart_origin
		if phase=="cast":
			if flight.is_empty():end=start.lerp(end,u)+Vector3.UP*sin(PI*u)*1.65
			else:
				var shot:Vector3=a.Cast.point(flight,r.age)-g.chart_origin
				end=(start-Vector3.UP*.38).lerp(shot,smoothstep(.0,.18,r.age))
		elif phase in ["waiting","nibble","bite"] and s.method==0:
			if phase=="nibble":
				float_dip=.036-.043*sin(t*13.);float_tilt+=load_amt
			elif phase=="bite":
				float_dip=.2*smoothstep(0.,.22,r.age);float_tilt+=load_amt
			end.y-=float_dip
		elif hanging:
			var span:=maxf(.32,r.cm*.01)
			var lip:Vector3=g.eye.to_global(Vector3(-.14+sin(t*2.2)*.027,span*.36,-maxf(.91,span*1.36)))
			end=end.lerp(lip,rise)
		elif s.method!=0 and phase=="waiting":end.y-=r.get("depth",.1)
	var distance:=origin.distance_to(end)
	var tier:=2 if distance>6. else 1 if distance>2. else 0
	var hooked:=phase in ["fight","landing","landed"]
	var waiting_for_skin:bool=phase=="fight" and a.stream.pending.has(Stream.path(Gear.D.data.species[r.species].id,0))
	if hooked and not waiting_for_skin and distance<36.:
		var f:Dictionary=Gear.D.data.species[r.species]
		var fish:=part("fish",f.id,tier)
		# Every species runs from the jaw at -X to the tail at +X.
		var size:=float(r.cm)/100./float(f.length)
		var roll:=(-PI*.5 if "halibut" in r.species else .0)*(1.-rise)
		var angle:=lerpf(-.14,-PI*.5+.07*sin(t*3.4),rise)
		var yaw:float=g.eye.global_rotation.y+rise*.16*sin(t*1.7)
		fish.global_basis=(Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,angle)*Basis(Vector3.RIGHT,roll)).scaled(Vector3.ONE*size)
		var clip:="Land" if phase!="fight" else "Surface" if r.progress>75. else "Struggle" if load_amt>.55 else "Hooked"
		sample("fish",clip,minf(r.age*.5,.998) if clip=="Land" else fmod(t/2.5,1.))
		var mouth:=end
		if distance<7. and s.hook!="":
			var hook:=part("hook",s.hook,tier)
			hook.global_basis=Basis(Vector3.UP,yaw);hook.global_position=end
			hook.global_position+=end-joint(hook,"LineEye")
			mouth=joint(hook,"BaitPin")
		fish.global_position=mouth
		fish.global_position+=mouth-joint(fish,"HookPoint")
	elif not hooked and (distance<40. or phase=="cast" or s.method==0):
		if s.method==0 and s.float!="":
			var bob:=part("float",s.float,tier)
			bob.global_position=end;bob.rotation.z=float_tilt;bob.rotation.y=g.eye.global_rotation.y
		if distance<7. or phase=="cast" or (s.method==2 and phase=="waiting"):
			for slot in ["leader","swivel","sinker","hook","bait"]:
				if s[slot]=="" or (slot=="sinker" and s.method!=1):continue
				var component:=part(slot,s[slot],tier)
				var offset:float={"leader":0.,"swivel":.21,"sinker":.15,"hook":.32,"bait":.337}[slot]
				if phase=="cast" and s.method!=0:offset-=.337
				component.global_position=end-Vector3.UP*offset
				if slot=="bait":
					if Gear.fitted("bait",s.bait):sample("bait","Troll" if s.method==3 else "Retrieve" if a.pulling else "Sink",fmod(t,1.))
					else:
						var pin:="TailPin" if s.bait=="WholeShrimp" else "Bridle" if s.bait in ["Ballyhoo","FlyingFish","AtlanticHerring","EuropeanPilchard"] else "BaitPin"
						component.global_position+=end-Vector3.UP*offset-joint(component,pin)
	var slack:=.018 if hanging else (.035+.21*(1.-load_amt))*(1.-clampf(r.get("progress",0.)*.009,0.,.9))
	if held and a.pulling:slack*=.28
	cord.clear_surfaces()
	cord.surface_begin(Mesh.PRIMITIVE_LINE_STRIP,thread)
	for j in 13:
		var k:=j/12.
		cord.surface_add_vertex(to_local(start.lerp(end,k)-Vector3.UP*sin(PI*k)*slack))
	cord.surface_end()
