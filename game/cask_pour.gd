extends Node3D
# Only provision casks receive this node. Fluid accounting stays in provisions.
const HEAD:=Vector3(0.,.396,0.)
static var stream:AudioStreamOggVorbis
static var wet:ShaderMaterial
static var plug:CylinderMesh
var jet:=MeshInstance3D.new()
var mesh:=ImmediateMesh.new()
var player:=AudioStreamPlayer3D.new()
var game
var rate:=0.
var sound:=0.
var age:=0.
var where:=""
var outlet:=Vector3.ZERO
var impact:=Vector3.ZERO
func configure(g):
	game=g
	name="WaterPour"
	if not plug:
		plug=CylinderMesh.new()
		plug.height=.004;plug.top_radius=.031;plug.bottom_radius=.031;plug.radial_segments=16
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color("#221c16");plug.material=mat
	var hole:=MeshInstance3D.new()
	hole.mesh=plug;hole.position=HEAD;add_child(hole)
	jet.mesh=mesh;jet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(jet);jet.hide()
	add_child(player)
	player.position=HEAD
	player.max_distance=13.;player.unit_size=1.8;player.max_db=0.
	player.bus=g.preferences.bus_for("Ship & gear",false)
	player.volume_db=-60.
	set_process(false)
func _ready():set_process(false)
func flow(actual:float,place:String):
	where=place
	rate=clampf(actual/4.,0.,1.)
	if rate>0.:set_process(true)
func _process(dt:float):
	var strength:=rate if game.active and game.page in ["","grill"] else 0.
	if game.eye.global_position.distance_squared_to(global_position)>28.*28.:strength=0.
	jet.visible=strength>.0001
	if jet.visible:
		age+=dt
		draw(strength)
	var target:=sqrt(strength) if not game.muted else 0.
	sound=move_toward(sound,target,dt*8.)
	if sound>.001:
		if not player.playing:
			if not stream:
				stream=AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes("res://sound/cask-pour.ogg"))
				stream.loop=true
			player.stream=stream
			player.play(fmod(float(get_instance_id()%801)*.013,stream.get_length()))
		player.volume_db=linear_to_db(sound)-2.
		player.pitch_scale=.89+.11*strength
	else:
		player.stop()
		if not jet.visible:set_process(false)
func floor_y(at:Vector3)->float:
	if where=="hold" or (where=="hand" and game.below):
		var p:Vector3=game.interior.to_local(at)
		return game.interior.to_global(Vector3(p.x,.015,p.z)).y
	if where=="deck" or (where=="hand" and not game.ashore):
		var p:Vector3=game.vessel.to_local(at)
		if absf(p.x)<game.stow.half_width(p.z) and absf(p.z)<game.stow.length*.48:
			return game.vessel.to_global(Vector3(p.x,game.stow.deck_top(p.z,p.x)+.015,p.z)).y
	var chart:Vector2=Vector2(at.x+game.chart_origin.x,at.z+game.chart_origin.z)
	if where=="shore" or (where=="hand" and game.ashore):
		var h=game.ocean.harbors.get(game.last_port)
		if h:return h.floor_at(game.atlas.local_at(game.last_port,chart))+.01
	return game.ocean.wave(chart,game.clock,game.storm)
func tube(a:Vector3,b:Vector3,r:float):
	var v:=(b-a).normalized()
	if v.length_squared()<.1:return
	var x:=v.cross(Vector3.RIGHT if absf(v.x)<.9 else Vector3.FORWARD).normalized()
	var y:=v.cross(x)
	for k in 5:
		var n0:=x*cos(TAU*k/5.)+y*sin(TAU*k/5.)
		var n1:=x*cos(TAU*(k+1)/5.)+y*sin(TAU*(k+1)/5.)
		for j in [0,1,2,2,1,3]:
			var n:=n0 if j<2 else n1
			mesh.surface_set_normal(n)
			mesh.surface_add_vertex((a if j%2==0 else b)+r*n)
func draw(amount:float):
	if not wet:
		var shader:=Shader.new()
		shader.code="""shader_type spatial;
render_mode cull_disabled, shadows_disabled;
void fragment(){
	float rim=pow(1.-abs(dot(NORMAL,VIEW)),2.);
	ALBEDO=mix(vec3(.25,.57,.67),vec3(.95,1.,1.),rim);
	ROUGHNESS=.15;SPECULAR=.85;ALPHA=.51+.39*rim;
}"""
		wet=ShaderMaterial.new();wet.shader=shader
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,wet)
	var axis:=global_basis.y.normalized()
	outlet=to_global(HEAD)
	var start:=outlet
	var speed:=.40+.63*amount
	var radius:=.005+.013*sqrt(amount)
	if axis.y>.1:
		# Water on an inclined head first reaches the downhill edge.
		var down:=(Vector3.DOWN+axis*axis.y).normalized()
		start+=down*.25
		tube(HEAD,to_local(start),radius*.7)
	var v:=axis*speed
	v.y=minf(0.,v.y)
	var endtime:=.4
	for j in 2:
		var h:=maxf(.003,start.y-floor_y(start+v*endtime))
		endtime=clampf((v.y+sqrt(v.y*v.y+19.62*h))/9.81,.007,1.1)
	var last:=to_local(start)
	for i in range(1,17):
		var t:=endtime*float(i)/16.
		impact=start+v*t+Vector3.DOWN*4.905*t*t
		var next:=to_local(impact)
		var pulse:=.88+.12*sin(33.*(age-t))
		if amount>.19 or sin(38.*(age-t))>0.:
			tube(last,next,radius*pulse/(1.+t*2.))
		last=next
	for i in 9:
		var t:=fposmod(age+i*.0831,.21)
		var kick:=Vector3(cos(i*2.4)*.47,1.05,sin(i*2.4)*.47)*sqrt(amount)
		var pt:=impact+kick*t+Vector3.DOWN*4.905*t*t
		if pt.y>impact.y:tube(to_local(pt),to_local(pt+Vector3.UP*.009),.0035)
	mesh.surface_end()
