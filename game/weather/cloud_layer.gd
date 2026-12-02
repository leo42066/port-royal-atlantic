extends Node

var effect: CompositorEffect
var driver: Node
var world_stack: Compositor
func attach(world: WorldEnvironment, sun: DirectionalLight3D, storm_light: OmniLight3D):
	if RenderingServer.get_current_rendering_method() != "forward_plus" or not RenderingServer.get_rendering_device(): return
	effect = load("res://addons/SunshineClouds2/SunshineClouds.gd").new()
	effect.resolution_scale = 1
	effect.clouds_sharpness = 0.38; effect.clouds_detail_power = 1.52
	effect.max_step_count = 90.0; effect.max_lighting_steps = 8.0
	effect.cloud_floor = 1350.0; effect.cloud_ceiling = 4200.0
	effect.extra_large_noise_scale = 68000.0; effect.large_noise_scale = 24000.0
	effect.medium_noise_scale = 6500.0; effect.small_noise_scale = 570.0
	effect.curl_noise_strength = 800.0; effect.min_step_distance = 65.0; effect.max_step_distance = 180.0
	effect.lighting_sharpness = 0.26; effect.blur_power = 0.55; effect.blur_quality = 1.0
	effect.ambient_occlusion_color = Color(0.45, 0.49, 0.56, 0.75)
	effect.lighting_travel_distance = 2600.0; effect.fog_effect_ground = 0.0; effect.use_environment_fog = 0.55
	world_stack = Compositor.new()
	world_stack.compositor_effects = [effect]; world.compositor = world_stack
	driver = load("res://addons/SunshineClouds2/SunshineCloudsDriver.gd").new()
	driver.ambience_sample_environment = world.environment
	driver.tracked_directional_lights.append(sun)
	driver.tracked_directional_light_shadow_steps.append(7)
	driver.tracked_point_lights.append(storm_light)
	driver.clouds_resource = effect
	driver.update_continuously = true
	add_child(driver)

func update_layer(weather: float, daylight: float, airflow: Vector3, speed: float):
	if not effect: return
	effect.clouds_coverage = lerpf(0.32, 0.92, weather)
	effect.clouds_density = lerpf(0.08, 0.75, weather)
	effect.lighting_density = lerpf(0.43, 1.16, weather)
	effect.cloud_ambient_color = Color(0.76, 0.81, 0.87).lerp(Color(0.45, 0.51, 0.57), weather) * maxf(daylight, 0.1)
	driver.wind_direction = airflow
	driver.extra_large_structures_wind_speed = speed * 0.8
	driver.large_structures_wind_speed = speed
	driver.medium_structures_wind_speed = speed * 0.85
	driver.small_structures_wind_speed = speed * 0.55

func _exit_tree():
	if not effect: return
	effect.enabled = false
	if world_stack: world_stack.compositor_effects = []
	if is_instance_valid(driver):
		driver.update_continuously = false
		driver.clouds_resource = null
	RenderingServer.call_on_render_thread(effect.clear_compute)
