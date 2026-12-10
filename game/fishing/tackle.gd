extends Node3D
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

func setup():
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
	v.stop();v.max_distance=115. if cue=="plip" else 25.;v.stream=sounds[cue][variation.randi_range(0,2)]
	v.global_position=at;v.pitch_scale=variation.randf_range(.91,1.09)
	v.volume_db={"cast":-17.,"plip":-13.,"splash":-12.,"strain":-23.,"creak":-22.,"land":-18.}[cue]
	v.play()

func splash(pos:Vector3,time:float,amount:float):
	var ring:=rings[ring_id];ring_id=(ring_id+1)%rings.size()
	ring.position=pos;ring.set_meta("birth",time);ring.set_meta("amount",amount);ring.show()
	splash_at=pos;splash_t=time

func clear_water():
	for n in rings:n.hide()
	for n in drops:n.hide()
	for v in audio:v.stop()
	splash_t=-100.

func shift_effects(delta:Vector3):
	splash_at+=delta
	for ring in rings:ring.position+=delta
	for voice in audio:voice.position+=delta

func draw(game,t:float):
	show()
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
