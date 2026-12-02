extends Node3D
var a
var econ
var ships: Array = []
var visuals: Dictionary = {}
var traveled: Dictionary = {}
const LANES = [[0, 1], [1, 2], [0, 3], [2, 5], [3, 4], [4, 6], [5, 7], [4, 8], [8, 9], [9, 16], [4, 16], [6, 10], [10, 11], [11, 12], [12, 13], [13, 14], [14, 15], [0, 15], [7, 5], [9, 4], [2, 0], [4, 10]]
func setup(atlas, e):
	a = atlas; econ = e
	for i in LANES.size():
		var r = LANES[i]; var dist = a.length_between(r[0], r[1])
		ships.append({"a": r[0], "b": r[1], "s": dist * fmod(0.12 + i * 0.361, 1.0), "wait": 0.0, "type": [0, 1, 2, 3, 4, 5, 6][i % 7], "g": "", "n": 0})
func cargo(s):
	for g in econ.stocks[s.a]:
		var n = mini(3, mini(econ.need(s.b, g), int(econ.stocks[s.a][g])))
		if n > 0:
			var k = str(s.b) + "/" + str(g); econ.inbound[k] = int(econ.inbound.get(k, 0)) + n
			econ.stocks[s.a][g] -= n; s.g = g; s.n = n; return
func update(dt: float, p: Vector2, clock: float, world, w: float):
	for i in ships.size():
		var s: Dictionary = ships[i]
		var route = a.route(s.a, s.b)
		if s.wait > 0: s.wait -= dt
		else:
			s.s += dt * (2.4 + float(i % 5) * 0.34)
			if s.s >= a.length_between(s.a, s.b):
				if s.n > 0:
					var key = str(s.b) + "/" + str(s.g); econ.inbound[key] = maxi(0, int(econ.inbound.get(key, 0)) - int(s.n))
					econ.stocks[s.b][s.g] = int(econ.stocks[s.b].get(s.g, 0)) + int(s.n)
				var old = s.a; s.a = s.b; s.b = old; s.s = 0.0; s.wait = 35.0 + (i % 4) * 9.0; s.n = 0; s.g = ""; cargo(s)
				route = a.route(s.a, s.b)


		var length: float = a.length_between(s.a, s.b)
		var anchorage:= minf(145.0 + 42.0 * (i % 4), length * 0.22)
		var d:= lerpf(anchorage, length - anchorage, clampf(float(s.s) / length, 0.0, 1.0))
		var lane_offset:= 8.0 * smoothstep(0.0, 55.0, minf(d - anchorage, length - anchorage - d))
		var idx = 0
		while idx < route.size() - 2:
			var leg = route[idx].distance_to(route[idx + 1])
			if d <= leg: break
			d -= leg; idx += 1
		var direction = (route[idx + 1] - route[idx]).normalized()
		var point: Vector2 = route[idx] + direction * d
		var offset = Vector2(- direction.y, direction.x) * lane_offset
		if a.height_at(point + offset) < -1.2: point += offset
		if point.distance_to(p) > 1050:
			if visuals.has(i): visuals[i].queue_free(); visuals.erase(i)
			continue
		if not visuals.has(i):
			var model = preload("res://fleet.gd").new(); model.build(s.type, false); add_child(model); visuals[i] = model
		var boat = visuals[i]; boat.position = Vector3(point.x, world.wave(point, clock, w), point.y)
		boat.rotation = Vector3(0.018 * sin(clock + i), - atan2(direction.x, - direction.y), 0.034 * sin(clock * 0.71 + i))
		var incoming:= Vector2(sin(world.wind_bearing), - cos(world.wind_bearing)) * float(world.wind_speed_mps)
		var local_airflow: Vector2 = incoming + direction * (0.0 if s.wait > 0 else 2.4 + float(i % 5) * 0.34)
		var relative_wind:= angle_difference(atan2(direction.x, - direction.y), atan2(local_airflow.x, - local_airflow.y))
		boat.animate(dt, 0.55, relative_wind, 0.19 if s.wait > 0 else 0.88, clock)
