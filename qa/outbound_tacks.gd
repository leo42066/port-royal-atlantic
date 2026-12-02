extends SceneTree
# Run against either PCK using a disposable Godot user profile.
var g
var failures := 0
var weather_time := 120.0

func _initialize():
	call_deferred("run")

func rudder(code: Key, down: bool):
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func reset_boat(where: Vector2, course: float, way: float):
	g.p = where
	g.heading = course
	g.speed = way
	g.turn = 0.0
	g.sail = 1.0
	g.trim = 0.12
	g.clock = weather_time
	g.navigation_remainder = Vector2.ZERO
	g.push_off_velocity = Vector2.ZERO
	g.collision_timer = 0.0

func edge(center: Vector2, normal: Vector2) -> Vector2:
	for metres in range(1, 600):
		if g.atlas.height_at(center + normal * metres) >= -0.6:
			return center + normal * maxf(0.0, metres - (g.Fleet.BEAM[g.econ.hull] * 0.5 + 0.61))
	return Vector2.INF

func check(value: bool, message: String):
	if not value:
		failures += 1
		print("FAIL ", message)

func run():
	g = load("res://voyage.tscn").instantiate()
	root.add_child(g)
	g.new_game(1, 0, 0)
	g.set_physics_process(false)
	g.set_process(false)
	g.inspecting = true
	g.tied = false
	g.anchored = false
	g.helm = true
	g.ashore = false
	for scenario in [[1691,120.0],[17,6420.0]]:
		weather_time = scenario[1]
		g.weather.configure(scenario[0])
		print("WEATHER seed=", scenario[0], " seconds=", weather_time)
		measure_channel()
	print("OUTBOUND RESULT ",failures)
	g.queue_free()
	await process_frame
	quit(int(failures>0))

func measure_channel():
	var route = g.atlas.route(1, 0)
	for leg in [1, 2]:
		var axis: Vector2 = route[leg].direction_to(route[leg+1])
		var mid: Vector2 = route[leg].lerp(route[leg+1], 0.55)
		var right := Vector2(-axis.y, axis.x)
		var bearing: float = g.weather.conditions(mid, weather_time).bearing
		var along := atan2(axis.x, -axis.y)
		for side in [-1, 0, 1]:
			var site: Vector2 = mid if side == 0 else edge(mid, right * side)
			check(site.is_finite(), "bank sample exists")
			if not site.is_finite(): continue
			reset_boat(site,along,0.0)
			for n in 240: g._physics_process(0.05)
			print("PARALLEL leg=%d side=%d course=%.1f wind=%.2f speed=%.2f travelled=%.1f m contact=%s" % [leg,side,rad_to_deg(along),g.wind_speed*1.94384,g.speed*1.94384,g.p.distance_to(site),g.collision_timer>0.0])
			if side==0 and absf(angle_difference(bearing,along))>deg_to_rad(40.0):
				check(g.p.distance_to(site)>6 and g.speed*1.94384>1.5,"making way along channel center")
			# Compare the exact same compass heading at both banks and in the middle.
			# Also measure the boat at 42 degrees to the actual wind at each site.
			var site_wind: float = g.weather.conditions(site, weather_time).bearing
			for course: float in [along, site_wind-deg_to_rad(42.0), site_wind+deg_to_rad(42.0)]:
				reset_boat(site, course, 0)
				# Keep a fixed sampling point for the matched near-bank polar; the tack test below sails freely.
				for n in 240:
					g.p = site
					g.clock = weather_time
					g._physics_process(0.1)
				print("MATCH leg=%d side=%d heading=%.1f TWA=%.1f wind=%.2f speed=%.2f" % [leg,side,rad_to_deg(course),rad_to_deg(angle_difference(g.from,course)),g.wind_speed*1.94384,g.speed*1.94384])
				if absf(absf(angle_difference(site_wind,course))-deg_to_rad(42.0))<.001:
					check(g.speed*1.94384>2.5,"42-degree close-hauled run")
		# Start parallel to the outbound bank in the easterly case, then bear away
		# under the helm's normal input. Can the player make way in mid-channel?
		if leg==1 and absf(angle_difference(bearing,along))<deg_to_rad(36):
			reset_boat(mid,along,0)
			var away := KEY_D if angle_difference(bearing,along)>0 else KEY_A
			rudder(away,true)
			for n in 240:
				g._physics_process(1.0/30.0)
				if absf(angle_difference(along,g.heading))>=deg_to_rad(15): break
			rudder(away,false)
			for n in 480: g._physics_process(1.0/30.0)
			var changed := absf(rad_to_deg(angle_difference(along,g.heading)))
			print("BEAR AWAY center heading change=%.1f speed=%.2f kn travel=%.1f m" % [changed,g.speed*1.94384,g.p.distance_to(mid)])
			check(changed<25 and g.speed*1.94384>2.5 and g.p.distance_to(mid)>10,"make way after a modest course correction in the center")
		for half_angle: float in [36.0,42.0]:
			for side in [-1,1]:
				reset_boat(mid,bearing+side*deg_to_rad(half_angle),2.2)
				var button := KEY_A if side==1 else KEY_D
				rudder(button,true)
				check(g.key(button)>0.0,"rudder input registered")
				var reached := false
				var minimum := 2.2
				for n in 420:
					g._physics_process(1.0/30.0)
					minimum = minf(minimum, g.speed)
					if side*angle_difference(bearing,g.heading)<=-deg_to_rad(half_angle):
						reached=true
						break
				rudder(button,false)
				check(reached and minimum*1.94384>=2.7,"retain steerage through tack")
				print("TACK leg=%d degrees=%.0f from=%d finished=%s minimum=%.2f kn travel=%.1f m" % [leg,half_angle*2,side,reached,minimum*1.94384,g.p.distance_to(mid)])
		reset_boat(mid,bearing,0)
		for n in 120: g._physics_process(0.1)
		check(g.speed<0.05,"no sustained drive head-to-wind")
