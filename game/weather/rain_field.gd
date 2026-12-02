extends MultiMeshInstance3D

const DROPS:= 6200
var finish:= ShaderMaterial.new()
var budget:= DROPS
var offset:= Vector3.ZERO
var last_clock:= -1.0

func _ready():
	var quad:= QuadMesh.new()
	quad.size = Vector2.ONE
	finish.shader = preload("res://shaders/local_rain.gdshader")
	quad.material = finish
	var field:= MultiMesh.new()
	field.transform_format = MultiMesh.TRANSFORM_3D
	field.use_custom_data = true
	field.mesh = quad
	field.instance_count = DROPS
	var random:= RandomNumberGenerator.new()
	random.seed = 48631
	for i in DROPS:
		field.set_instance_transform(i, Transform3D.IDENTITY)
		field.set_instance_custom_data(i, Color(random.randf(), random.randf(), random.randf(), random.randf()))
	multimesh = field
	custom_aabb = AABB(Vector3(-24, -14, -24), Vector3(48, 28, 48))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func sample_at(eye: Vector3, clock: float, fall: float, wind: Vector3, light: float):
	position = eye
	var velocity:= Vector3.DOWN * 13.0 + wind * 0.68
	var dt:= clock - last_clock if last_clock >= 0.0 else 0.0
	if dt >= 0.0 and dt < 5.0:
		offset = (offset + velocity * dt).posmodv(Vector3(42, 24, 42))
	last_clock = clock
	multimesh.visible_instance_count = roundi(budget * smoothstep(0.022, 0.79, fall))
	finish.set_shader_parameter("motion", offset)
	finish.set_shader_parameter("fall_axis", velocity.normalized())
	finish.set_shader_parameter("fall", fall)
	finish.set_shader_parameter("daylight", light)
