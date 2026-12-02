extends "res://weather/surface_weather.gd"

# One probability draw per incoming weather system. The regional solver supplies
# spatial variation. Interpolation uses the same two grids on the CPU and GPU.
const FAIR_SKY = 0
const OVERCAST = 1
const SHOWER = 2
const SQUALL = 3
const LEGACY = 4
const PROFILE_IDS = [2, 1, 13, 14]
var probability := 25
var category := FAIR_SKY
var minutes_left := 1
var sequence := RandomNumberGenerator.new()
var cover := 0.0
var last_cover := 0.0

func next_front() -> void:
	if sequence.randi_range(0,99) < probability:
		category = SQUALL if sequence.randf() < .20 else SHOWER
	else:
		category = OVERCAST if sequence.randf() < .40 else FAIR_SKY
	minutes_left = sequence.randi_range(4,9) if category == SHOWER else sequence.randi_range(10,20) if category == SQUALL else sequence.randi_range(7,16)
	climate = PROFILE_IDS[category]

func reset(seed_value:int, profile_index:int = -1):
	sequence.seed = seed_value
	if profile_index < 0:
		next_front()
	else:
		category = LEGACY
		minutes_left = sequence.randi_range(4,10)
		climate = profile_index
	super.reset(seed_value, climate)
	if category != LEGACY:
		current = target_grid()
		previous = current.duplicate()
		publish_field()
	cover = cloud_target()
	last_cover = cover

func cloud_target() -> float:
	return .32 if category == OVERCAST else .30 if category >= SHOWER and category != LEGACY else 0.

func cloud_cover() -> float:
	return lerpf(last_cover, cover, remainder / region.STEP)

func target_grid() -> PackedVector2Array:
	var grid := surface_grid()
	for i in grid.size():
		var cell := grid[i]
		if category < SHOWER:
			cell.x = 0.
		elif category == SHOWER:
			cell.x = clampf(.065 + cell.x * .54, .065, .58)
		elif category == SQUALL:
			cell.x = clampf(.32 + cell.x * .75, .32, 1.)
		grid[i] = cell
	return grid

func advance(delta:float, clock:float):
	remainder += maxf(delta,0.)
	var changed := false
	while remainder >= region.STEP:
		remainder -= region.STEP
		minutes_left -= 1
		if minutes_left <= 0:
			next_front()
			region.reset(profiles[climate],sequence.randi())
		region.daily_phase = fposmod(.41 + (clock - remainder) / 86400., 1.)
		region.tick()
		previous = current
		current = target_grid()
		for i in current.size():
			var target := current[i]
			target.x = move_toward(previous[i].x,target.x,.38)
			# Ground film outlasts a shower, including across a profile boundary.
			target.y = move_toward(previous[i].y, clampf(target.x*1.9,0.,1.), .21 if target.x>.025 else .085)
			current[i] = target
		last_cover = cover
		cover = move_toward(cover,cloud_target(),.16)
		changed = true
	if changed: publish_field()
	publish_phase(clock)

func rain_label(point:Vector2) -> String:
	if category == LEGACY: return super.rain_label(point)
	var amount := sample(point).x
	if category == SQUALL and amount > .56: return "HEAVY RAIN"
	return "MODERATE RAIN" if amount>.28 else "PASSING SHOWER"

func snapshot() -> Dictionary:
	var saved := super.snapshot()
	saved["front"] = {"kind":category,"left":minutes_left,"rng":sequence.state,"current":current,"cover":cover,"last_cover":last_cover,"regional_seed":region.seed_value}
	return saved

func restore(saved:Dictionary, seed_value:int, clock:float, old_storm:float):
	var front:Dictionary = saved.get("front",{})
	super.restore(saved, int(front.get("regional_seed",seed_value)),clock,old_storm)
	if front.get("current",PackedVector2Array()).size() == COUNT:
		category = clampi(front.kind,FAIR_SKY,LEGACY)
		minutes_left = maxi(1,front.left)
		sequence.state = front.rng
		current = front.current.duplicate()
		cover = front.cover
		last_cover = front.last_cover
	else:
		# Previous releases saved the atmosphere and preceding grid. Preserve both.
		category = LEGACY
		minutes_left = sequence.randi_range(4,10)
	publish_field()
	publish_phase(clock)
