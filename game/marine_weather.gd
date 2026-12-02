extends RefCounted

# Chart distances are game metres. Time and wind speeds use real seconds and m/s.
# These scales belong to the compressed chart, independent of the sailing clock.
const CELL_SPACING := Vector2(44000.0, 16000.0)
const TROPICAL_TRACK := Vector2(-0.9701, 0.2425)
const ATLANTIC_TRACK := Vector2(0.8, -0.6)

class Cell:
	var center: Vector2
	var half_size: Vector2
	var strength: float
	var electrical_seed: int

class Conditions:
	var bearing := 0.0
	var speed_mps := 0.0
	var rain := 0.0
	var outflow := 0.0
	var bank := 0.0
	var bank_direction := Vector2.RIGHT
	var downdraft := Vector2.ZERO
	var flow := Vector2.ZERO

var seed_value: int
var phases := PackedFloat64Array()
var cells: Dictionary = {}
var turbulence := FastNoiseLite.new()
var origin_offsets: Array[Vector2] = []
var strengths := PackedFloat64Array()

func _init():
	configure(1691)

func configure(value: int):
	seed_value = value
	turbulence.seed=value
	turbulence.frequency=1.0
	turbulence.fractal_octaves=2
	cells.clear()
	phases.clear()
	origin_offsets.clear()
	strengths.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(value, 6971))
	for i in 6:
		phases.append(rng.randf_range(0.0, TAU))
	for i in 2:
		origin_offsets.append(Vector2(rng.randf(), rng.randf()) * CELL_SPACING)
		strengths.append(rng.randf_range(-1.0, 1.0))

func cell_at(key: Vector3i) -> Cell:
	if cells.has(key):
		return cells[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector4i(key.x, key.y, key.z, seed_value))
	var cell := Cell.new()
	cell.center = (Vector2(key.x, key.y) + Vector2(rng.randf_range(0.23, 0.77), rng.randf_range(0.1, 0.9))) * CELL_SPACING
	cell.half_size = Vector2(rng.randf_range(3200.0, 4900.0), rng.randf_range(3500.0, 6200.0))
	cell.strength = rng.randf_range(0.57, 1.0)
	cell.electrical_seed=rng.randi()
	if cells.size() > 256:
		cells.clear()
	cells[key] = cell
	return cell

func passing_weather(point: Vector2, seconds: float, northern: bool) -> Conditions:
	var layer := int(northern)
	var track := ATLANTIC_TRACK if northern else TROPICAL_TRACK
	var cross_track := track.orthogonal()
	var motion := 7.8 if northern else 6.4
	var field := Vector2(point.dot(track) - seconds * motion, point.dot(cross_track)) + origin_offsets[layer]
	var region := Vector2i((field / CELL_SPACING).floor())
	var result := Conditions.new()
	var bearing_sum := Vector2.ZERO
	for x in range(region.x - 1, region.x + 2):
		for y in range(region.y - 1, region.y + 2):
			var cell := cell_at(Vector3i(x, y, layer))
			var delta := field - cell.center
			var relative := delta / cell.half_size
			var distance := relative.length()
			if distance >= 2.35:
				continue
			var bank := cell.strength * (1.0 - smoothstep(0.65, 2.35, distance))
			var towards := -track * delta.x - cross_track * delta.y
			bearing_sum += bank * bank * towards.normalized()
			result.bank = maxf(result.bank, bank)
			result.rain = maxf(result.rain, cell.strength * (1.0 - smoothstep(0.22, 1.0, distance)))
			# Cool air descends in the rain shaft and spreads out at the surface.
			# The gradient of the elliptical cold pool sets its local direction.
			var gradient := track * relative.x / cell.half_size.x + cross_track * relative.y / cell.half_size.y
			var profile := smoothstep(0.0, 0.56, distance) * (1.0 - smoothstep(0.76, 1.45, distance))
			var outflow := cell.strength * profile
			result.outflow = maxf(result.outflow, outflow)
			result.downdraft += gradient.normalized() * (10.2 * outflow)
	if bearing_sum.length_squared() > 0.000001:
		result.bank_direction = bearing_sum.normalized()
	return result

func northern_weight(point: Vector2) -> float:
	return smoothstep(20000.0, 50500.0, -point.y)

func conditions(point: Vector2, seconds: float) -> Conditions:
	var north := northern_weight(point)
	var result := passing_weather(point, seconds, north == 1.0)
	if north > 0.0 and north < 1.0:
		var other := passing_weather(point, seconds, true)
		var bank_vector := result.bank_direction * result.bank * (1.0 - north) + other.bank_direction * other.bank * north
		if bank_vector.length_squared() > 0.000001:
			result.bank_direction = bank_vector.normalized()
		result.bank = lerpf(result.bank, other.bank, north)
		result.rain = lerpf(result.rain, other.rain, north)
		result.outflow = lerpf(result.outflow, other.outflow, north)
		result.downdraft = result.downdraft.lerp(other.downdraft, north)

	# East/south chart axes. Surface flow turns towards lower pressure through
	# friction. Evaluate the gradient at synoptic distances; the cells above
	# and the near-surface eddies below move over playable water in real time.
	var latitude := deg_to_rad(clampf(18.0 - point.y / 2445.0, 11.0, 47.0))
	var coriolis := 2.0 * 0.000072921 * sin(latitude)
	var broad := point * 42.0
	var pressure_gradient := pressure_mode(broad, seconds, Vector2(.8,.6), 2850000., 49., 6.8, phases[0])
	pressure_gradient += pressure_mode(broad, seconds, Vector2(-.35,.93675), 1820000., 32., -4.5, phases[1])
	pressure_gradient += pressure_mode(broad, seconds, Vector2(.96,-.28), 3520000., 61., 9.8, phases[2])
	var pressure_wind := Vector2(pressure_gradient.y,-pressure_gradient.x) / (1.22 * coriolis)
	var trades := Vector2(-6.85,1.55).rotated(strengths[0]*.12)
	var westerlies := Vector2(5.6,-2.8).rotated(strengths[1]*.21)
	var background := trades.lerp(westerlies,north) + pressure_wind.rotated(-.22)*.74
	# Eddies advect with the regional flow. They perturb both components. A
	# weakening or near-cancelling wind is allowed to go light or back around.
	var transport := trades.lerp(westerlies,north)
	var eddy := (point - transport * seconds) / 480.0
	var gust := Vector2(turbulence.get_noise_2d(eddy.x,eddy.y),turbulence.get_noise_2d(eddy.x+139.7,eddy.y-58.3))
	result.flow = background + result.downdraft + gust * (.46 + .8*result.outflow)
	result.speed_mps = result.flow.length()
	result.bearing = atan2(-result.flow.x,result.flow.y)
	return result

func pressure_mode(point:Vector2, seconds:float, normal:Vector2, wavelength:float, amplitude_pa:float, speed:float, phase:float)->Vector2:
	var k:=TAU/wavelength
	return normal * (amplitude_pa*k*cos(k*(normal.dot(point)-speed*seconds)+phase))

# Each electrically active cell owns a timeline of discharges. The observer
# only selects which nearby events to render or hear. It never places them.
const HEARING_RANGE := 14500.0
func strikes_between(observer:Vector2, begin:float, end:float)->Array:
	var events: Array = []
	for layer in 2:
		var track:=ATLANTIC_TRACK if layer==1 else TROPICAL_TRACK
		var cross_track:=track.orthogonal()
		var motion:=7.8 if layer==1 else 6.4
		var field:=Vector2(observer.dot(track)-end*motion,observer.dot(cross_track))+origin_offsets[layer]
		var region:=Vector2i((field/CELL_SPACING).floor())
		for x in range(region.x-1,region.x+2):
			for y in range(region.y-2,region.y+3):
				var cell:=cell_at(Vector3i(x,y,layer))
				if cell.strength<.68 or field.distance_to(cell.center)>HEARING_RANGE+5500.+(end-begin)*motion:continue
				var interval:=lerpf(81.,28.,inverse_lerp(.68,1.,cell.strength))
				for slot in range(floori(begin/interval),floori(end/interval)+1):
					var event_seed:=hash(Vector2i(cell.electrical_seed,slot))
					var rng:=RandomNumberGenerator.new()
					rng.seed=event_seed
					var when:float=(slot+rng.randf_range(.08,.92))*interval
					if when<=begin or when>end:continue
					var angle:=rng.randf_range(0.,TAU)
					var offset:=Vector2.from_angle(angle)*sqrt(rng.randf())*cell.half_size*.68
					var axes:=cell.center-origin_offsets[layer]+offset+Vector2(when*motion,0.)
					var foot:=track*axes.x+cross_track*axes.y
					var north:=northern_weight(foot)
					var activity:=north if layer==1 else 1.-north
					if rng.randf()>=activity or observer.distance_to(foot)>HEARING_RANGE:continue
					events.append({"seed":event_seed,"time":when,"foot":foot,"cloud":rng.randf()<.48,"energy":rng.randf_range(.68,1.12)})
	return events
