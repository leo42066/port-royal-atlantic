extends Node3D

const OIL = preload("res://environment/oil-lantern.glb")
const REGIONAL = {
	"spanish": preload("res://environment/spanish-hanging.glb"),
	"french": preload("res://environment/french-wall.glb"),
	"dutch": preload("res://environment/dutch-oil.glb")
}
const BURNER = Vector3(.452,1.635,0.)
var panes:=ShaderMaterial.new()
var lights:Array[OmniLight3D]=[]
var fires:Array[MeshInstance3D]=[]
var last_glow:=-1.
# Berth entries carry both wicks and the two outer pier corners in local coordinates.
var berths: Array[Dictionary] = []
var intensity_scale := 1.0
var steady := false
var outer:=ShaderMaterial.new()

func use_working_light():
	intensity_scale=ProjectSettings.get_setting("voyage/lighting/working_lantern_multiplier",1.0)

func _init():
	panes.shader=preload("res://environment/lantern-glass.gdshader")
	outer.shader=preload("res://environment/flame.gdshader")

func light_at(at:Vector3,radius:float,shadows:=false)->OmniLight3D:
	var lamp:=OmniLight3D.new()
	lamp.position=at
	lamp.light_color=Color("#ffb674")
	lamp.light_energy=0.
	lamp.omni_range=radius
	lamp.omni_attenuation=1.10
	lamp.shadow_enabled=shadows
	lamp.light_size=.018
	lamp.distance_fade_enabled=true
	lamp.distance_fade_begin=29.
	lamp.distance_fade_length=14.
	add_child(lamp);lights.append(lamp);lamp.hide()
	return lamp

func finish_model(parent:Node3D,scene:PackedScene,mode:String,alternate:bool,base:bool):
	var assembly:Node3D=scene.instantiate()
	parent.add_child(assembly)
	for item:MeshInstance3D in assembly.find_children("*","MeshInstance3D",true,false):
		var tag:=str(item.name).to_lower()
		if tag=="post" and mode!="post" or tag=="bracket" and mode=="portable" or base and alternate and tag in ["glass","housing"]:
			item.hide()
			continue
		item.visibility_range_end=100. if mode=="post" else 62.
		if tag=="glass":
			item.material_override=panes
			item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if tag in ["core","flame"]:
			item.hide()
		if tag in ["core","flame","burner"]:item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func fixture(base:Vector3,angle:float,mode:String,style:="",shadows:=false)->OmniLight3D:
	var holder:=Node3D.new()
	add_child(holder);holder.position=base;holder.rotation.y=angle
	var alt:bool=REGIONAL.has(style)
	finish_model(holder,OIL,mode,alt,true)
	if alt:finish_model(holder,REGIONAL[style],mode,true,false)
	flame_at(holder.transform*BURNER)
	return light_at(holder.transform*BURNER,4.2,shadows)

static var wick_mesh:ArrayMesh
static func wick_shape()->ArrayMesh:
	if wick_mesh:return wick_mesh
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radii:=[.002,.0068,.008,.0064,.0037,.0015,.0002]
	for ring in range(radii.size()-1):
		for side in 12:
			for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(0,1),Vector2i(1,0),Vector2i(1,1)]:
				var level:int=ring+corner.y
				var angle:float=TAU*(side+corner.x)/12.
				var h:float=float(level)/(radii.size()-1)
				tool.set_uv(Vector2(float(side+corner.x)/12.,h))
				tool.add_vertex(Vector3(cos(angle)*radii[level],h*.045-.014,sin(angle)*radii[level]))
	tool.generate_normals()
	wick_mesh=tool.commit()
	return wick_mesh

func flame_at(at:Vector3):
	var flame:=MeshInstance3D.new()
	flame.mesh=wick_shape()
	flame.material_override=outer
	flame.position=at
	flame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flame)
	fires.append(flame)
	flame.hide()

func wick(at:Vector3,radius:float):
	flame_at(at)
	light_at(at,minf(radius,4.2))

func deck_fixture(center:Vector3):
	fixture(center-BURNER,0.,"portable")

func candle_fixture(center:Vector3):
	deck_fixture(center)
	var burner:=find_child("burner",true,false) as MeshInstance3D
	if burner:burner.hide()
	var candle:=MeshInstance3D.new()
	var wax:=CylinderMesh.new()
	wax.top_radius=.024;wax.bottom_radius=.025;wax.height=.092
	wax.radial_segments=14;wax.rings=0
	var beeswax:=StandardMaterial3D.new()
	beeswax.albedo_color=Color("#d8ba80");beeswax.roughness=.84
	candle.mesh=wax;candle.material_override=beeswax
	candle.position=center+Vector3.DOWN*.068
	add_child(candle)

func illumination(solar:float,t:float):
	t+=float(get_instance_id()%163)*.734
	var twilight:=1.-smoothstep(-.095,.085,solar)
	if last_glow<0. or (last_glow>.008)!=(twilight>.008):
		for flame in fires:flame.visible=twilight>.008
	last_glow=twilight
	if twilight>.008:
		outer.set_shader_parameter("flutter",t)
	for i in lights.size():
		var lamp:=lights[i];lamp.visible=twilight>.008
		var flame_energy := .66+.041*sin(t*5.41+1.2*sin(t*2.3))+.014*sin(t*13.11)+.006*sin(t*7.83+i)
		lamp.light_energy=twilight*flame_energy*intensity_scale
