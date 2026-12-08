extends Node3D

const SOUND_SPEED:= 343.0
const AUDIO_RADIUS:= 14500.0
const LOOKBACK:= 45.0
const THUNDER_MIX_GAIN_DB := 6.0
const THUNDER = preload("res://assets/thunder.wav")
const ForgeThunder = preload("res://addons/atmosphere_forge/fx/thunder_bank.gd")
var thunder_bank := ForgeThunder.new()
var weather_bus: StringName = &"Master"
var last_query:= - INF
var bursts: Array = []
var pending: Array = []
var voices: Array[AudioStreamPlayer3D] = []
var intensity:= 0.0
var source:= Vector3.ZERO
var light:= OmniLight3D.new()
var core:= StandardMaterial3D.new()
var halo:= StandardMaterial3D.new()

func _ready():
	for m in [core, halo]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	core.disable_fog = true
	core.emission_enabled = true
	core.emission = Color(0.82, 0.9, 1.0)
	core.emission_energy_multiplier = 3.0
	core.albedo_color = Color(4.4, 4.8, 5.8)
	halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo.albedo_color = Color(0.7, 0.78, 1.0, 0.17)
	light.light_color = Color(0.82, 0.88, 1.0)
	light.omni_range = 2200.0
	light.omni_attenuation = 0.85
	light.shadow_enabled = false
	light.light_cull_mask = 1
	light.hide()
	add_child(light)

func reset():
	for burst in bursts:
		burst.node.hide()
		burst.node.queue_free()
	for voice in voices:
		voice.stop()
		voice.queue_free()
	voices.clear()
	bursts.clear()
	pending.clear()
	last_query = - INF
	intensity = 0.0
	light.hide()



func channel(a: Vector3, b: Vector3, rng: RandomNumberGenerator, levels: int, roughness: float) -> PackedVector3Array:
	var points:= PackedVector3Array([a, b])
	for depth in levels:
		var next:= PackedVector3Array()
		for k in points.size() - 1:
			var start:= points[k]
			var end:= points[k + 1]
			var axis:= (end - start).normalized()
			var irregular:= Vector3(rng.randfn(), rng.randfn() * 0.58, rng.randfn()).slide(axis)
			next.append(start)
			next.append((start + end) * 0.5 + irregular * start.distance_to(end) * roughness)
		next.append(b)
		points = next
	return points

func segment(mesh: ImmediateMesh, path: PackedVector3Array, radius: float):
	for i in path.size() - 1:
		var a:= path[i]
		var b:= path[i + 1]
		var axis:= (b - a).normalized()
		var right:= axis.cross(Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.FORWARD).normalized() * radius
		var forward:= axis.cross(right)
		for w in [right, forward]:
			for p in [a - w, b - w, b + w, a - w, b + w, a + w]: mesh.surface_add_vertex(p)

func geometry(paths: Array, widths: Array, scale_factor: float, mat: Material) -> MeshInstance3D:
	var mesh:= ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in paths.size(): segment(mesh, paths[i], widths[i] * scale_factor)
	mesh.surface_end()
	var object:= MeshInstance3D.new()
	object.mesh = mesh
	object.material_override = mat.duplicate()
	object.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return object

func shape(event: Dictionary, atlas) -> Dictionary:
	var rng:= RandomNumberGenerator.new()
	rng.seed = event.seed
	var foot: Vector2 = event.foot
	var height:= maxf(0.0, atlas.height_at(foot))
	var ground:= Vector3(foot.x, height, foot.y)
	var base:= rng.randf_range(640.0, 1030.0)
	var top:= Vector3(rng.randf_range(-260.0, 260.0), base, rng.randf_range(-260.0, 260.0))
	var end:= Vector3.ZERO
	if event.cloud:
		end = Vector3(rng.randf_range(-750.0, 750.0), base * rng.randf_range(0.57, 0.88), rng.randf_range(-840.0, 840.0))
	var trunk:= channel(top, end, rng, 5, 0.14)
	var paths: Array = [trunk]
	var widths: Array = [1.6]
	for i in rng.randi_range(4, 7):
		var at:= rng.randi_range(5, 24)
		var span:= rng.randf_range(92.0, 290.0)
		var branch_end:= trunk[at] + Vector3(rng.randf_range(-1.0, 1.0) * span, - span * 0.6, rng.randf_range(-1.0, 1.0) * span)
		branch_end.y = maxf(34.0, branch_end.y)
		var branch:= channel(trunk[at], branch_end, rng, 3, 0.19)
		paths.append(branch); widths.append(0.72)
		if i % 2 == 0:
			var twig:= branch[4] + Vector3(rng.randf_range(-54.0, 54.0), -32.0, rng.randf_range(-59.0, 59.0))
			twig.y = maxf(22.0, twig.y)
			paths.append(channel(branch[4], twig, rng, 2, 0.19)); widths.append(0.31)
	var pulses:= PackedFloat32Array([0.0])
	for i in rng.randi_range(0, 3):
		pulses.append(pulses[-1] + rng.randf_range(0.058, 0.122))
	return {"ground": ground, "trunk": trunk, "paths": paths, "widths": widths, "pulses": pulses, "time": event.time, "power": event.energy}

func closest_source(listener: Vector3, ground: Vector3, trunk: PackedVector3Array) -> Vector3:
	var best:= ground + trunk[0]
	var q:= listener - ground
	for i in trunk.size() - 1:
		var nearest:= ground + Geometry3D.get_closest_point_to_segment(q, trunk[i], trunk[i + 1])
		if listener.distance_squared_to(nearest) < listener.distance_squared_to(best): best = nearest
	return best

func enqueue(event: Dictionary, atlas, t: float, listener: Vector3, restore: bool):
	var age: float = t - event.time
	var model:= shape(event, atlas)
	var nearest:= closest_source(listener, model.ground, model.trunk)
	var distance:= listener.distance_to(nearest)
	if distance < AUDIO_RADIUS and (not restore or age < distance / SOUND_SPEED):
		pending.append({"time": event.time, "ground": model.ground, "trunk": model.trunk, "seed": event.seed})
	if age > 0.52: return
	var node:= Node3D.new()
	add_child(node); node.position = model.ground
	node.add_child(geometry(model.paths, model.widths, 3.5, halo))
	node.add_child(geometry(model.paths, model.widths, 1.0, core))
	model.node = node
	bursts.append(model)

func pulse(burst: Dictionary, t: float) -> float:
	var age: float = t - burst.time
	var power:= 0.0
	for k in burst.pulses.size():
		var elapsed: float = age - burst.pulses[k]
		if elapsed >= 0.0:
			power = maxf(power, exp(- elapsed / (0.042 if k == 0 else 0.03)) / (1.0 + 0.18 * k))
	return power * float(burst.power)

func play_thunder(at: Vector3, distance: float, event_seed: int):
	if distance >= AUDIO_RADIUS: return
	var voice:= AudioStreamPlayer3D.new()
	voice.stream = thunder_bank.next_clip(distance,event_seed)
	voice.bus = weather_bus
	voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	voice.max_distance = 0.0
	var far:= clampf(distance / AUDIO_RADIUS, 0.0, 1.0)
	voice.volume_db = THUNDER_MIX_GAIN_DB + clampf(-1.0 - 11.0 * log(1.0 + distance / 520.0) / log(10.0) - 7.0 * far, -43.0, -1.0)
	voice.set_meta("natural_gain", voice.volume_db)
	voice.attenuation_filter_cutoff_hz = lerpf(11000.0, 700.0, sqrt(far))
	voice.attenuation_filter_db = -16.0
	voice.pitch_scale = 1.0
	add_child(voice); voice.global_position = at
	voices.append(voice)
	voice.finished.connect(func (): voices.erase(voice); voice.queue_free(), CONNECT_ONE_SHOT)
	voice.play()

func advance(weather, atlas, t: float, listener: Vector3, muted: bool, paused: bool):
	for voice in voices:
		voice.stream_paused = paused
		voice.volume_db = -80.0 if muted else float(voice.get_meta("natural_gain"))
	if paused: return
	var restore:= not is_finite(last_query) or t < last_query or t - last_query > 2.0
	if restore: reset()
	if restore or t - last_query >= 0.04:
		var start:= maxf(- 1e-05, t - LOOKBACK) if restore else last_query
		for event in weather.strikes_between(Vector2(listener.x, listener.z), start, t):
			enqueue(event, atlas, t, listener, restore)
		last_query = t
	intensity = 0.0
	light.hide()
	for i in range(bursts.size() - 1, -1, -1):
		var burst: Dictionary = bursts[i]
		if t - float(burst.time) > 0.52:
			burst.node.hide(); burst.node.queue_free(); bursts.remove_at(i); continue
		var local_power:= pulse(burst, t)
		burst.node.visible = local_power > 0.06

		burst.node.get_child(0).material_override.albedo_color = Color(0.7, 0.78, 1.0, 0.17 * minf(local_power, 1.0))
		var transmission:= exp(- listener.distance_to(burst.node.position) * 0.00016)
		var luminous: StandardMaterial3D = burst.node.get_child(1).material_override
		luminous.albedo_color = Color(4.4, 4.8, 5.8) * local_power * transmission
		luminous.emission_energy_multiplier = 3.0 * local_power * transmission
		var aim: Vector3 = burst.ground + burst.trunk[burst.trunk.size() / 2]
		var received:= local_power / (1.0 + pow(listener.distance_to(aim) / 3100.0, 1.6))
		if received > intensity:
			intensity = received; source = aim
			light.position = aim; light.light_energy = 380.0 * local_power; light.visible = local_power > 0.025
	for i in range(pending.size() - 1, -1, -1):
		var event: Dictionary = pending[i]
		var at:= closest_source(listener, event.ground, event.trunk)
		var distance:= listener.distance_to(at)
		if (t - float(event.time)) * SOUND_SPEED >= distance:
			if not muted and distance < AUDIO_RADIUS: play_thunder(at, distance, event.seed)
			pending.remove_at(i)
