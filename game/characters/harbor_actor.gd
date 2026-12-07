extends Node3D

# Character forward is local +Z. Hands, feet and gaze all use the same metre-scale space.
var role := ""
var duty := ""
var seed_phase := 0.0
var rig:Skeleton3D
var face:MeshInstance3D
var bones := {}
var rest := {}
var height_ratio := 1.0
var home := Vector3.ZERO
var station_yaw := 0.0
var dwell:=1.38
var travel_span := 7.0
var walking_speed := 1.05
var next_pose := -1.0
var last_sample := -1.0
var greeting_started := -100.0
var visitor_present := false
var attention := 0.0
var ground_follow := false
var clock_offset := 0.0
var stride := 0.0
var pace := 0.0
var hand_prop:Node3D
static var colorways:Dictionary={}
static var quaternius:Dictionary={}
var style:=""
func motion_row(clip:String,cycle:float)->PackedFloat32Array:
	var frames:Array=quaternius[clip]
	var sample:=fposmod(cycle,1.)*frames.size()
	var idx:=floori(sample)
	var a:Array=frames[idx];var b:Array=frames[(idx+1)%frames.size()]
	var values:=PackedFloat32Array();values.resize(a.size())
	for j in values.size():values[j]=lerpf(a[j],b[j],sample-idx)
	return values
var book:Node3D
var work_tip := Vector3.ZERO

func configure(kind:String, job:String, offset:float):
	role=kind;duty=job;seed_phase=offset;home=position;station_yaw=rotation.y
	if duty=="walk":
		if quaternius.is_empty():quaternius=JSON.parse_string(FileAccess.get_file_as_string("res://data/quaternius_motion.json"))
		style="Walk_Formal_Loop" if kind=="clerk" else "Walk_Loop"
	var packed:PackedScene=load("res://characters/"+kind+".glb")
	var body=packed.instantiate();add_child(body)
	rig=body.find_children("*","Skeleton3D",true,false)[0]
	for item in body.find_children("*","MeshInstance3D",true,false):
		item.visibility_range_end=110
		if item.get_blend_shape_count()>=2:face=item
		if duty in ["walk","carry"] and item.name=="Tailored clothing":
			var swatch=posmod(roundi(offset*11),4)
			if swatch:
				for surface in item.mesh.get_surface_count():
					var original=item.mesh.surface_get_material(surface)
					if original is StandardMaterial3D and original.resource_name in ["Wool broadcloth","Breeches","Dyed headcloth"]:
						var key=kind+"/"+original.resource_name+"/"+str(swatch)
						if not colorways.has(key):
							var m=original.duplicate()
							m.albedo_color=m.albedo_color*[Color.WHITE,Color("#cdc5af"),Color("#a4bbc5"),Color("#c8a38c")][swatch]
							colorways[key]=m
						item.set_surface_override_material(surface,colorways[key])
	for i in rig.get_bone_count():
		var key=rig.get_bone_name(i);bones[key]=i;rest[key]=rig.get_bone_global_rest(i).origin
	height_ratio=rest["neck_01"].y/1.5173
	travel_span=6.2+fmod(offset*1.9,3.6);walking_speed=.97+fmod(offset,.29)
	if duty=="ledger" or duty=="carry" or duty=="twine":
		hand_prop=preload("res://characters/tools.gd").new().create(duty)
		add_child(hand_prop)
	if duty in ["ledger","counter","twine"]:daylight_in_room()
	if duty=="ledger":
		book=preload("res://characters/tools.gd").new().create("book");add_child(book)
		book.position=Vector3(-.015,.933,.365)
	update_actor(0,global_position+Vector3.BACK*50,true)

func daylight_in_room():
	var fill=OmniLight3D.new()
	fill.light_color=Color("#ffe2bc");fill.light_energy=.70 if duty=="ledger" else .36
	fill.omni_range=3.1;fill.omni_attenuation=1.35;fill.distance_fade_enabled=true
	fill.distance_fade_begin=12;fill.distance_fade_length=9
	fill.position=Vector3(-.79,1.98,1.08);add_child(fill)

func rotation_on(name_key:String,value:Vector3):
	rig.set_bone_pose_rotation(bones[name_key],Quaternion.from_euler(value))

func align(name_key:String,rest_direction:Vector3,desired:Vector3):
	var id:int=bones[name_key];var par=rig.get_bone_parent(id)
	var parent_basis=rig.get_bone_global_pose(par).basis.orthonormalized()
	rig.set_bone_pose_rotation(id,Quaternion(rest_direction.normalized(),(parent_basis.inverse()*desired).normalized()).normalized())

func ik_chain(start:String,middle:String,end:String,target:Vector3,pole:Vector3):
	var origin:Vector3=rig.get_bone_global_pose(bones[start]).origin
	var first:Vector3=rest[middle]-rest[start];var second:Vector3=rest[end]-rest[middle]
	var delta=target-origin;var length=clampf(delta.length(),absf(first.length()-second.length())+.001,first.length()+second.length()-.0003)
	var axis=delta.normalized()
	var outward=(pole-axis*pole.dot(axis)).normalized()
	var reach=(first.length_squared()-second.length_squared()+length*length)/(2.*length)
	var bend=axis*reach+outward*sqrt(maxf(.00001,first.length_squared()-reach*reach))
	align(start,first,bend);align(middle,second,axis*length-bend)

func set_bone_world_basis(key:String,basis:Basis):
	var child:int=bones[key];var parent=rig.get_bone_parent(child)
	var parent_basis=rig.get_bone_global_pose(parent).basis.orthonormalized()
	rig.set_bone_pose_rotation(child,(parent_basis.inverse()*basis).orthonormalized().get_rotation_quaternion())

func palm(side:String,direction:Vector3,across:Vector3):
	var base_forward:Vector3=(rest["middle_01_"+side]-rest["hand_"+side]).normalized()
	var line:Vector3=(rest["index_01_"+side]-rest["pinky_01_"+side]).normalized()
	var base_x=line.slide(base_forward).normalized()
	var forward=direction.normalized();var x=across.slide(forward).normalized()
	if x.length_squared()<.01:return
	var neutral=Basis(base_x,forward.cross(base_x),base_forward)
	var posed=Basis(x,forward.cross(x),forward)
	set_bone_world_basis("hand_"+side,posed*neutral.inverse())

var activity:=""
var itinerary:=PackedVector2Array()
var leg_index:=0
var next_plan:=0.
func scheduled(t:float,dt:float)->void:
	var town=get_parent()
	var hour:=fposmod(float(town.civil_hour)+seed_phase*.055,24.)
	var next:="Home" if hour<6. or hour>=21. else ("Dock work" if hour<12. or hour>=14. and hour<17. else ("Visit merchant" if hour<14. else "Social visit"))
	var at:=Vector2(position.x,position.z)
	if next!=activity or t>=next_plan and (itinerary.is_empty() or leg_index<itinerary.size()):
		activity=next
		var goal:=Vector2(home.x,home.z)
		match next:
			"Dock work":goal=town.service("receiving")+Vector2(4.,2.+fmod(seed_phase,4.))
			"Visit merchant":goal=town.service("shop")+Vector2(3.,1.)
			"Social visit":goal=town.service("office")+Vector2(5.,-2.)
		itinerary=town.walking_route(at,goal)
		leg_index=0;next_plan=t+(120. if not itinerary.is_empty() else 1.5)
	if leg_index>=itinerary.size():pace=0.;return
	var dest:=itinerary[leg_index]
	if at.distance_to(dest)<.35:leg_index+=1;return
	var step:=at.move_toward(dest,walking_speed*dt)
	if not town.accessible(step):
		leg_index=itinerary.size();pace=0.;return
	position=Vector3(step.x,town.floor_at(step),step.y)
	rotation.y=lerp_angle(rotation.y,atan2(dest.x-at.x,dest.y-at.y),minf(1.,dt*6.))
	pace=1.;stride+=step.distance_to(at)/1.13

func route_motion(t:float):
	var leg_time=travel_span/walking_speed
	var turn_time=dwell
	var cycle=fposmod(t+seed_phase*2.3,2*(leg_time+turn_time))
	var reverse=cycle>=leg_time+turn_time;var seg=fmod(cycle,leg_time+turn_time)
	var u=clampf(seg/leg_time,0,1);var ramp=.075
	var distance_fraction=u
	if u<ramp:distance_fraction=u*u/(2*ramp)
	elif u>1-ramp:distance_fraction=1-ramp-pow(1-u,2)/(2*ramp)
	else:distance_fraction=u-ramp/2
	distance_fraction/=1-ramp
	pace=clampf(minf(u,1-u)/ramp,0,1) if seg<leg_time else 0.
	var traveled=distance_fraction*travel_span
	stride=traveled/1.13+seed_phase*.21
	var path_axis=Vector3(sin(station_yaw),0,cos(station_yaw))
	position=home+path_axis*((travel_span*.5-traveled) if reverse else (traveled-travel_span*.5))
	if ground_follow:position.y=get_parent().floor_at(Vector2(position.x,position.z))
	var turnaround=smoothstep(leg_time+.09,leg_time+turn_time-.12,seg)
	rotation.y=station_yaw+(PI if reverse else 0.)+PI*turnaround

func leg_motion(side:String,sg:float,phase:float):
	var u=fposmod(phase,1.)
	var z=lerpf(.2825,-.2825,u*2.) if u<.5 else lerpf(-.2825,.2825,smoothstep(0.,1.,(u-.5)*2.))
	var lift=0. if u<.5 else sin((u-.5)*TAU)*.090
	var ankle:Vector3=rest["foot_"+side];ankle.x=sg*.11*height_ratio
	ankle.z+=pace*z;ankle.y+=pace*lift
	ik_chain("thigh_"+side,"calf_"+side,"foot_"+side,ankle,Vector3(sg*.12,0,1))
	var pitch=pace*(.14*sin(PI*clampf((u-.40)/.16,0,1))-.11*sin(PI*clampf((u-.80)/.18,0,1)))
	set_bone_world_basis("foot_"+side,Basis(Vector3.RIGHT,pitch))

func update_actor(t:float,viewer:Vector3,force:=false):
	var distance=global_position.distance_to(viewer)
	if not force and distance>110:return
	if not force and t>=last_sample and t<next_pose:return
	var dt=clampf(t-last_sample,0.,.15) if last_sample>=0 and t>=last_sample else .04
	last_sample=t;next_pose=t+(.0 if distance<11 else .045 if distance<28 else .13)
	if duty in ["walk","carry"]:
		var offset=to_local(viewer)
		if not force and distance<2.1 and offset.z>0 and absf(offset.x)<.85:
			clock_offset+=dt
		if ground_follow and get_parent().completed:
			if distance<2.1 and offset.z>0 and absf(offset.x)<.85:pace=0.
			else:scheduled(t,dt)
		else:route_motion(t-clock_offset)
	var eye=to_local(viewer);var near_visitor=eye.z>-.30 and distance<(3.0 if visitor_present else 2.5)
	if near_visitor and not visitor_present:greeting_started=t
	visitor_present=near_visitor
	var during=t-greeting_started
	var greet=0.0
	if near_visitor and during>=0:
		greet=smoothstep(0.,.54,during)*(1.-smoothstep(2.15,3.45,during))
	attention=move_toward(attention,greet,dt*2.8)
	var beat=t+seed_phase;var breath=sin(beat*1.53);var sway=sin(stride*TAU)
	var sample:=PackedFloat32Array()
	if duty=="walk":
		sample=motion_row("Idle_Loop",(t+seed_phase)/2.5)
		var moving:=motion_row(style,stride)
		for j in sample.size():sample[j]=lerpf(sample[j],moving[j],pace)
	var pelvis:Vector3=rig.get_bone_rest(bones["pelvis"]).origin
	pelvis+=Vector3(pace*.019*sway,-.016+pace*.012*cos(stride*2*TAU),-.005)
	rig.set_bone_pose_position(bones["pelvis"],pelvis)
	var working=duty in ["ledger","counter","twine"]
	var work=1.-attention if working else 0.
	rotation_on("pelvis",Vector3(0,pace*.068*sway,.008*sin(beat*.49)))
	rotation_on("spine_01",Vector3(.055*work+.016*breath,-pace*.047*sway,0))
	rotation_on("spine_03",Vector3(.068*work+.006*breath,-pace*.065*sway,.009*sin(beat*.62)))
	if not sample.is_empty():
		rotation_on("spine_03",Vector3(.012*breath,sample[12]*.80,sample[13]*.78))
	var yaw=clampf(atan2(eye.x,eye.z),-.70,.70)
	var up=clampf(atan2(eye.y-rest["head"].y,Vector2(eye.x,eye.z).length()),-.35,.35)
	rotation_on("neck_01",Vector3(.11*work-attention*up*.45,.38*attention*yaw+.04*sin(beat*.55),.014*sin(beat*.39)))
	rotation_on("head",Vector3(.16*work-attention*up*.48+.045*attention*sin(during*3.8),.48*attention*yaw+.05*sin(beat*.42),-.02*work))
	for side in ["l","r"]:
		var gaze_yaw=attention*clampf(yaw*.14,-.20,.20)+.032*sin(beat*2.22)
		rotation_on("eye_"+side,Vector3(.045*work-attention*up*.08,gaze_yaw,0.))
	var bl=fposmod(beat,3.81+.09*fmod(seed_phase,4.));var blink=smoothstep(0.,.075,bl)*(1.-smoothstep(.082,.192,bl))
	if face:
		face.set_blend_shape_value(0,blink);face.set_blend_shape_value(1,blink*.98)
		face.set_blend_shape_value(2,.08+attention*.29)
	for side in ["l","r"]:
		var sg=1. if side=="l" else -1.;var phase=stride+(0. if side=="l" else .5)
		leg_motion(side,sg,phase)
		var wrist=Vector3(sg*.213,.86+.014*breath,.040+pace*.14*sin(phase*TAU))*height_ratio
		var fingers=Vector3(sg*.025,-1,.16);var across=Vector3(-sg*.20,.05,.95)
		if working:
			match duty:
				"ledger":
					if side=="r":
						var pen_x=-.103+fmod(beat*.024,.131)+.009*sin(beat*7.8)
						wrist=Vector3(pen_x-.029,book.position.y+.079+.006*cos(beat*7.8),.239+.010*sin(beat*6.9))
						work_tip=Vector3(pen_x+.010,book.position.y+.022,.367+.011*sin(beat*6.9))
					else:wrist=Vector3(.152,1.000,.246)
				"counter":wrist=Vector3(sg*(.169+.023*sin(beat*1.27)),1.07+.033*cos(beat*1.27+sg),.239+.046*sin(beat*1.08+sg))
				"twine":wrist=Vector3(sg*(.110+.033*sin(beat*2.2)),1.032+sg*.022*cos(beat*2.2),.243)
			fingers=Vector3(-sg*.28,-.41,.95);across=Vector3(-sg,.12,0)
			if side=="r":
				wrist=wrist.lerp(Vector3(-.175,1.225,.190),attention*.85)
				fingers=fingers.lerp(Vector3(.22,.54,.82),attention*.82)
		elif duty=="crew":
			if activity=="Helm":wrist=Vector3(sg*.20,1.10,.30)
			elif activity=="Tend sheets":wrist=Vector3(sg*.13,1.07+.12*sin(beat+sg),.27)
			elif activity=="Bow lookout" and side=="r":wrist=Vector3(-.15,1.53,.17)
		elif duty=="carry":
			wrist=Vector3(sg*.227,.995,.237)*height_ratio
			fingers=Vector3(-sg*.78,-.13,.63);across=Vector3(0,.9,.1)
		if not sample.is_empty():
			var k:=0 if side=="l" else 6
			align("upperarm_"+side,rest["lowerarm_"+side]-rest["upperarm_"+side],Vector3(sample[k],sample[k+1],sample[k+2]))
			align("lowerarm_"+side,rest["hand_"+side]-rest["lowerarm_"+side],Vector3(sample[k+3],sample[k+4],sample[k+5]))
		else:ik_chain("upperarm_"+side,"lowerarm_"+side,"hand_"+side,wrist,Vector3(sg*.85,-.92,-.28))
		palm(side,fingers,across)
		var curl=.17 if not working else .19
		if duty=="carry":curl=.38
		if duty=="ledger" and side=="r":curl=.44*(1.-attention*.8)
		var hinge:Vector3=(rest["index_01_"+side]-rest["pinky_01_"+side]).normalized()*sg
		for finger in ["index","middle","ring","pinky"]:
			var knuckle=finger+"_02_"+side
			rig.set_bone_pose_rotation(bones[knuckle],Quaternion(hinge,curl*(.6 if finger=="index" else 1.)))

	if ground_follow:
		var left=rig.get_bone_global_pose(bones["foot_l"]).origin.y-rest["foot_l"].y
		var right=rig.get_bone_global_pose(bones["foot_r"]).origin.y-rest["foot_r"].y
		position.y=get_parent().floor_at(Vector2(position.x,position.z))-minf(left,right)-.009

	if hand_prop:
		if duty=="ledger":
			var hand=rig.get_bone_global_pose(bones["index_02_r"]).origin
			var tip=work_tip.lerp(hand+Vector3(.026,-.040,.036),attention)
			var axis=(hand-tip).normalized()
			if axis.length_squared()>.5:
				var vx=Vector3.RIGHT.slide(axis).normalized()
				hand_prop.transform=Transform3D(Basis(vx,axis,vx.cross(axis)).orthonormalized(),tip)
		elif duty=="carry":hand_prop.position=Vector3(0,1.015,.281)*height_ratio+Vector3(0,breath*.003,0)
		else:hand_prop.position=Vector3(0,1.009,.302)

