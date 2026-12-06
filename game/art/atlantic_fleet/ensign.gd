extends MeshInstance3D
const CLOTH=preload("res://art/atlantic_fleet/ensign.gdshader")
func setup(kind:String,top:Vector3):
	var plane=PlaneMesh.new();plane.orientation=PlaneMesh.FACE_Z;plane.size=Vector2(1.87,.61);plane.subdivide_width=18;plane.subdivide_depth=5
	mesh=plane;position=top;var m=ShaderMaterial.new();m.shader=CLOTH
	m.set_shader_parameter("design",0 if kind=="fluyt" else (1 if kind=="galleon" else 2));material_override=m;extra_cull_margin=2.
func fly(wind:float,clock:float):
	if has_meta("flag_ref"):
		var flag=get_meta("flag_ref").get_ref()
		if flag and is_inside_tree():global_basis=flag.global_basis
		return
	rotation.y=wind+PI*.5;material_override.set_shader_parameter("phase",fposmod(clock,100.))
