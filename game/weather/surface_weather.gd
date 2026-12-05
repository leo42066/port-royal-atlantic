extends RefCounted


const METRES_PER_CHART_METRE:= 4.0
const FAIR:= 2
const WET:= 14
const STARTING_CLIMATES:= [1, 2, 2, 3, 6, 13, 14, 15]
const COUNT:= ForgeRegionalWeather.N * ForgeRegionalWeather.N
var region:= ForgeRegionalWeather.new()
var profiles:= ForgePresetCatalog.load_all()
var climate:= FAIR
var remainder:= 0.0
var previous:= PackedVector2Array()
var current:= PackedVector2Array()
var field_texture: ImageTexture
var atlas
var roof_index:= -1
var roof_bounds: Array
var roof_image: Image
var roof_texture: Texture2D
var roof_extent: Rect2

func initialize(chart):
	atlas = chart
	roof_bounds = JSON.parse_string(FileAccess.get_file_as_string("res://data/roof_bounds.json"))
	region.terrain_sampler = site
	reset(1691, FAIR)
	select_port(0)

func site(metres: Vector2) -> Vector2:
	var h: float = atlas.mapped_height(metres / METRES_PER_CHART_METRE)
	return Vector2(maxf(h, 0.0), smoothstep(- 0.4, 0.8, h))

func reset(seed_value: int, profile_index: int = -1):
	climate = STARTING_CLIMATES[posmod(seed_value, STARTING_CLIMATES.size())] if profile_index < 0 else profile_index
	region.reset(profiles[climate], seed_value)
	remainder = 0.0
	current = surface_grid()
	previous = current.duplicate()
	publish_field()
	publish_phase(0.0)

func liquid_fraction(kind: String) -> float:
	match kind:
		"Snow", "Hail": return 0.0
		"Sleet": return 0.45
	return 1.0

func surface_grid() -> PackedVector2Array:
	var result:= PackedVector2Array()
	result.resize(COUNT)
	for z in region.N:
		for x in region.N:
			var at:= Vector3(x * region.CELL, 0.0, z * region.CELL)
			var sample:= region.sample(at)
			result[z * region.N + x] = Vector2(sample.precipitation * liquid_fraction(sample.precipitation_type), sample.wetness)
	return result

func publish_field():
	var img:= Image.create_empty(region.N, region.N, false, Image.FORMAT_RGBAF)
	for i in COUNT:
		img.set_pixel(i % region.N, i / region.N, Color(previous[i].x, previous[i].y, current[i].x, current[i].y))
	if field_texture: field_texture.update(img)
	else: field_texture = ImageTexture.create_from_image(img)
	RenderingServer.global_shader_parameter_set("voyage_rain_grid", field_texture)

func publish_phase(clock: float):

	RenderingServer.global_shader_parameter_set("voyage_surface_time", Vector4(METRES_PER_CHART_METRE / region.WIDTH, remainder / region.STEP, fposmod(clock, 1024.0), 1.0))

func advance(delta: float, clock: float):
	remainder += delta
	var changed:= false
	while remainder >= region.STEP:
		region.daily_phase = fposmod(0.41 + (clock - remainder) / 86400.0, 1.0)
		region.tick()
		remainder -= region.STEP
		previous = current
		current = surface_grid()
		changed = true
	if changed: publish_field()
	publish_phase(clock)

func sample(point: Vector2) -> Vector2:
	var grid_at:= point * METRES_PER_CHART_METRE / region.CELL
	var cell:= Vector2i(grid_at.floor())
	var f:= grid_at - Vector2(cell)
	var result:= Vector2.ZERO
	for j in 2:
		for i in 2:
			var idx:= region.index(cell.x + i, cell.y + j)
			var weight: float = (f.x if i else 1.0 - f.x) * (f.y if j else 1.0 - f.y)
			result += previous[idx].lerp(current[idx], remainder / region.STEP) * weight
	return result

func rain_label(point: Vector2) -> String:
	var metres:= point * METRES_PER_CHART_METRE
	var observation:= region.sample(Vector3(metres.x, 0.0, metres.y), remainder)
	if observation.storm_stage == "Mature": return "THUNDERSTORM"
	return str(observation.precipitation_type).to_upper()

func select_port(index: int):
	if roof_index == index: return
	roof_index = index
	var pattern=int(atlas.ports[index].get("template",index))
	var b = roof_bounds[pattern]
	roof_extent = Rect2(b[0], b[1], b[2], b[3])
	roof_texture = load("res://weather/exposure/port_%d.png" % pattern)
	roof_image = roof_texture.get_image()
	if roof_image.is_compressed(): roof_image.decompress()
	var port: Dictionary = atlas.ports[index]
	RenderingServer.global_shader_parameter_set("voyage_roof_map", roof_texture)
	var axis:= Vector2.from_angle(port.angle)
	RenderingServer.global_shader_parameter_set("voyage_port_frame", Vector4(port.p.x, port.p.y, axis.x, axis.y))
	RenderingServer.global_shader_parameter_set("voyage_roof_extent", Vector4(b[0], b[1], b[2], b[3]))

func exposed(local: Vector2) -> bool:
	if not roof_extent.has_point(local): return true
	var px:= Vector2i((local - roof_extent.position) / roof_extent.size * Vector2(roof_image.get_size()))
	return roof_image.get_pixelv(px).r > 0.5

func snapshot() -> Dictionary:
	return {"version": 1, "climate": climate, "air": region.air, "water": region.water, "wind": region.flow, "ticks": region.ticks, "remainder": remainder, "previous": previous, "phase": region.daily_phase}

func restore(saved: Dictionary, seed_value: int, clock: float, old_storm: float):
	var id: int = saved.get("climate", -1)
	if saved.get("version", 0) != 1 or id < 0 or id >= profiles.size() or saved.get("air", []).size() != COUNT or saved.get("water", []).size() != COUNT or saved.get("wind", []).size() != COUNT or saved.get("previous", []).size() != COUNT:
		reset(seed_value, WET if old_storm > 0.32 else FAIR)
	else:
		reset(seed_value, id)
		region.air = saved.air; region.water = saved.water; region.flow = saved.wind
		region.ticks = maxi(0, saved.ticks); region.elapsed = region.ticks * region.STEP; region.daily_phase = saved.phase
		remainder = clampf(saved.remainder, 0.0, region.STEP - 1e-06)
		previous = saved.previous; current = surface_grid()
		publish_field()
	publish_phase(clock)
