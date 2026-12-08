extends Node3D
const Fish=preload("res://fishing/fish_model.gd")
var pole:=Node3D.new()
var joints:Array[Node3D]=[]
var tip:Node3D
var cork:=Node3D.new()
var bait:=Node3D.new()
var fish:=Fish.new()
var cord:=ImmediateMesh.new()
var cord_view:=MeshInstance3D.new()
var line_mat:StandardMaterial3D
var rings:Array[MeshInstance3D]=[]
var drops:Array[MeshInstance3D]=[]
var audio:Array[AudioStreamPlayer3D]=[]
var sounds:Dictionary={}
var variation:=RandomNumberGenerator.new()
var next_voice:=0
var ring_id:=0
var splash_t:=-100.
var splash_at:=Vector3.ZERO
var wave_y:float

func material(c:String,rough:=.65) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=Color(c);m.roughness=rough
	return m

func segment(parent:Node3D,a:Vector3,b:Vector3,ra:float,rb:float,m:Material):
	var part:=MeshInstance3D.new()
	var shape:=CylinderMesh.new()
	shape.height=a.distance_to(b);shape.top_radius=rb;shape.bottom_radius=ra;shape.radial_segments=14;shape.rings=1
	part.mesh=shape;part.material_override=m;parent.add_child(part)
	part.position=(a+b)*.5;part.quaternion=Quaternion(Vector3.UP,(b-a).normalized())

func oval(parent:Node3D,pos:Vector3,dims:Vector3,m:Material):
	var n:=MeshInstance3D.new();var s:=SphereMesh.new();s.radial_segments=14;s.rings=7;s.radius=.5;s.height=1.
	n.mesh=s;n.material_override=m;n.scale=dims;n.position=pos;parent.add_child(n)

func setup():
	var wood:=material("#a87d49",.58)
	wood.albedo_texture=preload("res://assets/wood.jpg")
	wood.uv1_scale=Vector3(.28,1.8,1.)
	var cane:=material("#ab8454");var thread:=material("#5a4837")
	add_child(pole)
	segment(pole,Vector3.DOWN*.14,Vector3.UP*.24,.022,.020,wood)
	for i in 24:
		var y:float=-.11+i*.006
		segment(pole,Vector3.UP*y,Vector3.UP*(y+.0035),.0228,.0225,thread)
	var parent:=pole
	for i in 13:
		var joint:=Node3D.new();parent.add_child(joint);joint.position.y=.24 if i==0 else .175
		var r:=lerpf(.020,.003,float(i)/13.)
		segment(joint,Vector3.ZERO,Vector3.UP*.175,r,lerpf(.020,.003,float(i+1)/13.),wood if i<6 else cane)
		if i in [3,7,11]:
			for turn in 4: segment(joint,Vector3.UP*(.008+turn*.006),Vector3.UP*(.011+turn*.006),r+.0014,r+.0014,thread)
		joints.append(joint);parent=joint
	tip=Node3D.new();parent.add_child(tip);tip.position.y=.175
	add_child(cork)
	oval(cork,Vector3.ZERO,Vector3(.060,.117,.060),material("#bb8a58",.91))
	segment(cork,Vector3.DOWN*.095,Vector3.UP*.125,.005,.003,material("#836249"))
	segment(cork,Vector3.UP*.064,Vector3.UP*.119,.0048,.0042,material("#ddc49a"))
	add_child(bait)
	var iron:=material("#4e4940",.32)
	var arc=[Vector3(0,.026,0),Vector3(0,-.016,0),Vector3(.006,-.025,0),Vector3(.017,-.024,0),Vector3(.022,-.016,0),Vector3(.019,-.004,0)]
	for i in arc.size()-1:segment(bait,arc[i],arc[i+1],.0016,.0007 if i==4 else .0016,iron)
	oval(bait,Vector3(.004,-.008,0),Vector3(.022,.038,.018),material("#ab7766"))
	add_child(fish);fish.hide()
	line_mat=material("#9d967d");line_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	cord_view.mesh=cord;cord_view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(cord_view)
	for i in 5:
		var ring:=MeshInstance3D.new();var mesh:=TorusMesh.new();mesh.inner_radius=.48;mesh.outer_radius=.50;mesh.rings=40;mesh.ring_segments=5
		var foam:=material("#b7cdca");foam.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.mesh=mesh;ring.material_override=foam;ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.set_meta("birth",-100.);add_child(ring);ring.hide();rings.append(ring)
	for i in 8:
		var d:=MeshInstance3D.new();var grain:=SphereMesh.new();grain.radial_segments=6;grain.rings=3
		d.mesh=grain;d.scale=Vector3(.018,.032,.018);d.material_override=material("#a3bcbf",.23)
		add_child(d);d.hide();drops.append(d)
	variation.randomize()
	for cue in ["cast","plip","splash","strain","creak","land"]:
		var bank: Array[AudioStreamWAV]=[]
		for i in 3: bank.append(AudioStreamWAV.load_from_file("res://fishing/audio/%s%d.wav"%[cue,i]))
		sounds[cue]=bank
	for i in 5:
		var voice:=AudioStreamPlayer3D.new();voice.bus=&"Atlantic Ship & gear local";voice.unit_size=3.;voice.max_distance=25.
		add_child(voice);audio.append(voice)
	hide()

func sound(cue:String,at:Vector3,muted:bool):
	if muted:return
	var v:=audio[next_voice];next_voice=(next_voice+1)%audio.size()
	v.stop();v.stream=sounds[cue][variation.randi_range(0,2)]
	v.global_position=at;v.pitch_scale=variation.randf_range(.91,1.09)
	v.volume_db={"cast":-17.,"plip":-13.,"splash":-12.,"strain":-23.,"creak":-22.,"land":-18.}[cue]
	v.play()

func splash(pos:Vector3,time:float,amount:float):
	var ring:=rings[ring_id];ring_id=(ring_id+1)%rings.size()
	ring.position=pos;ring.set_meta("birth",time);ring.set_meta("amount",amount);ring.show()
	splash_at=pos;splash_t=time

func clear_water():
	cord.clear_surfaces();fish.hide();cork.hide();bait.hide()
	for n in rings:n.hide()
	for n in drops:n.hide()
	for v in audio:v.stop()
	splash_t=-100.

func point_cord(start:Vector3,end:Vector3,sag:float):
	cord.clear_surfaces()
	# Local vertices retain precision even near the outer edge of the chart.
	cord_view.position=start
	var delta:=end-start
	cord.surface_begin(Mesh.PRIMITIVE_LINE_STRIP,line_mat)
	for i in 15:
		var u:=float(i)/14.;cord.surface_add_vertex(delta*u-Vector3.UP*sin(u*PI)*sag)
	if bait.visible:cord.surface_add_vertex(bait.global_position-start)
	cord.surface_end()

func shift_effects(delta:Vector3):
	splash_at+=delta
	for ring in rings:ring.position+=delta
	for voice in audio:voice.position+=delta

func draw(game,r:Dictionary,t:float,flight:float,landing:float):
	show()
	var phase:String=r.get("phase","idle")
	var tension:float=r.get("tension",0.)*.01
	var cast_frac:=clampf(float(r.get("age",0.))/flight,0.,1.) if phase=="cast" else 1.
	var snap:float=sin(cast_frac*PI*2.)*(1.-cast_frac)*.68 if phase=="cast" else 0.
	var hold:=Transform3D(Basis.from_euler(Vector3(-1.03+snap+tension*.19,.02,-.14)),Vector3(.30,-.42,-.50))
	pole.global_transform=game.eye.global_transform*hold
	for i in joints.size():
		var u:=float(i+1)/joints.size()
		joints[i].rotation.x=-(.004+tension*.098*u+snap*.024*u)
	var start:=tip.global_position
	fish.visible=phase=="landing" or (phase=="fight" and r.progress>=63.)
	if phase in ["idle","landed"]:
		cork.global_position=start-Vector3.UP*.53
		bait.global_position=cork.global_position-Vector3.UP*.22
		cork.show();bait.hide();point_cord(start,cork.global_position,.035)
		return
	var at:Vector2=r.float_at
	var y:float=game.ocean.wave(at,t,game.storm)
	wave_y=y
	var end:Vector3=Vector3(at.x,y+.044,at.y)-game.chart_origin
	if phase=="cast":
		end=start.lerp(end,cast_frac)+Vector3.UP*sin(PI*cast_frac)*1.6
	elif phase=="fight":
		end.y+=sin(t*7.)*.055-.05*tension
	elif phase=="landing":
		var u:=smoothstep(0.,landing,float(r.age))
		end=end.lerp(game.eye.to_global(Vector3(-.09,-.23,-.94)),u)+Vector3.UP*sin(u*PI)*.32
	cork.show();bait.visible=phase in ["cast","landing"]
	cork.global_position=end;cork.rotation.z=.09*sin(t*2.2)+tension*.51
	bait.global_position=end-Vector3.UP*.12
	if fish.visible:
		fish.configure(r.species,r.cm);fish.swim(t*(11.+4.*tension))
		fish.global_position=end-Vector3.UP*(.10 if phase=="landing" else .07)
		var toward:Vector3=game.eye.global_position-end
		fish.rotation=Vector3(.15*sin(t*7.),-atan2(toward.z,toward.x),.82 if phase=="landing" else .13*sin(t*5.))
		fish.global_position-=fish.global_basis.x*.39
	point_cord(start,end, maxf(.025,.28*(1.-tension)) if phase!="landing" else .035)
	for ring in rings:
		if not ring.visible:continue
		var a:float=t-float(ring.get_meta("birth"));var strength:float=ring.get_meta("amount")
		if a>1.15 or a<0.:ring.hide();continue
		var p:=Vector2(ring.position.x+game.chart_origin.x,ring.position.z+game.chart_origin.z)
		ring.position.y=game.ocean.wave(p,t,game.storm)+.019
		var scale_x:=.08+a*(.74+strength*.55)
		ring.scale=Vector3(scale_x,.32,scale_x*.93)
		ring.material_override.albedo_color=Color(.72,.82,.81,.44*(1.-a/1.15))
	var age:=t-splash_t
	for i in drops.size():
		var d:=drops[i];d.visible=age>=0. and age<.36
		if d.visible:
			var angle:=i*2.399;d.position=splash_at+Vector3(cos(angle)*age*.72,age*(1.35+.19*(i%4))-age*age*4.4,sin(angle)*age*.72)
