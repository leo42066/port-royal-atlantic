extends Node3D

var atlas
var harbors:Dictionary={}
var stands=preload("res://art/field/coast_flora.gd").new()
var coast:=preload("res://terrain/atlantic_coast.gd").new()
var passage:=preload("res://art/passage/landscape.gd").new()
var last_tile:=Vector2i(-9999,-9999)
var lightning:=preload("res://storm_lightning.gd").new()
var wind_sea=preload("res://wind_sea.gd").new()
var wind_bearing:=deg_to_rad(80.)
var wind_speed_mps:=6.3
var bank_strength:=0.
var shelter_at:=Vector2.ZERO
var grass:=preload("res://art/field/herbs.gd").new()
var atmosphere:=AtmosphereForge.new()
var scrub_mesh:Mesh
var outcrop_mesh:Mesh
var foliage:Mesh
var water:MeshInstance3D
var water_mat:ShaderMaterial
var canopy_leaves:=preload("res://addons/cosmo_tree_gen/materials/leaves_01.tres")
var sun:DirectionalLight3D
var environment:Environment
var surface_weather
var rain:=preload("res://weather/rain_field.gd").new()
var sound:=preload("res://weather/coastal_audio.gd").new()
var ambience:Array[AudioStreamPlayer]=[]
var life:=preload("res://environment/atlantic_life.gd").new()
var residents:Array[Node3D]=[]
var resident_origins:Array[Vector3]=[]
var solid_buildings:Array[Rect2]=[]

var panama
var inland
func wave(p:Vector2, t:float, storm:float)->float:
	if inland and not inland.nearby.is_empty():
		var elevation:float=inland.raised_surface(p)
		if is_finite(elevation):return elevation
	if panama and p.y>=15120. and p.y<=16992. and absf(p.x-panama.center(p.y))<panama.width(p.y)+18.:return panama.surface(p)
	var calm := .22+.78*smoothstep(22,150,p.distance_to(shelter_at))
	var bed:=float(atlas.mapped_height(p))
	var depth_factor:=smoothstep(-.12,3.5,-bed)
	return calm*(depth_factor*wind_sea.displacement(p,t)+shore_wash(p,t,bed))

func shore_wash(point:Vector2,t:float,bed:float)->float:
	if bed< -4. or bed>.4:return 0.
	var strength:=.10+.15*minf(1.5,wind_sea.swell.dot(Vector4.ONE))
	var phase:=t*.87+bed*2.2+.7*sin(point.x*.016+point.y*.021)
	return strength*(1.-smoothstep(.3,4.,-bed))*(sin(phase)+.22*sin(phase*2.-.7))

func ready_world():
	surface_weather.initialize(atlas)
	var world := WorldEnvironment.new()
	environment=Environment.new()
	environment.background_mode=Environment.BG_SKY
	environment.sky=Sky.new()
	environment.sky.radiance_size=Sky.RADIANCE_SIZE_256
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution=.55
	environment.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	environment.ssao_enabled=RenderingServer.get_current_rendering_method()=="forward_plus"
	environment.ssao_radius=1.25;environment.ssao_intensity=1.40
	environment.ssao_detail=.55
	environment.adjustment_enabled=true
	environment.adjustment_contrast=1.055;environment.adjustment_saturation=1.04
	environment.ambient_light_color=Color("#d1dce3")
	environment.ambient_light_energy=.83
	environment.tonemap_mode=Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure=1.03
	environment.fog_enabled=true
	environment.fog_light_color=Color("#97b0b5")
	environment.fog_sky_affect=0
	world.environment=environment
	add_child(world)
	sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-46,-43,0)
	sun.light_color=Color("#fff2d3")
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=170
	sun.shadow_bias=.035;sun.shadow_normal_bias=.75
	add_child(sun)
	water=MeshInstance3D.new()
	water.mesh=water_grid()
	water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water_mat=ShaderMaterial.new()
	water_mat.shader=preload("res://shaders/sea.gdshader")
	water_mat.set_shader_parameter("normal_a",preload("res://art/ocean/Water_N_A.png"))
	water_mat.set_shader_parameter("normal_b",preload("res://art/ocean/Water_N_B.png"))
	water_mat.set_shader_parameter("flow_map",preload("res://art/ocean/Water_UV.png"))
	water_mat.set_shader_parameter("foam_map",preload("res://art/ocean/Foam.png"))
	water_mat.set_shader_parameter("caustics",preload("res://art/ocean/Caustic.png"))
	water.material_override=water_mat
	water.extra_cull_margin=8
	add_child(water)
	atlas.terrain_source.bind_material(water_mat)
	add_child(coast)
	coast.setup(atlas)
	foliage=canopy_mesh()
	scrub_mesh=coastal_mesh(preload("res://assets/island_tree_01.glb"))
	outcrop_mesh=coastal_mesh(preload("res://assets/coast_rocks_01.glb"))
	add_child(lightning)
	add_child(grass)
	add_child(passage);add_child(stands);stands.rocks=outcrop_mesh
	atmosphere.host_space=world
	atmosphere.host_sun=sun
	atmosphere.audio_enabled=false
	atmosphere.voyage=surface_weather.world
	add_child(atmosphere)
	atmosphere.set_process(false)
	environment=atmosphere.env
	sound.attach(self)
	add_child(life);life.setup(atlas,sound.weather_bus)
	ambience=sound.voices
	lightning.weather_bus=sound.weather_bus
	add_child(rain)

func reset_presentation():
	atmosphere.reset_cell()
	lightning.reset()
	atmosphere.flash_event.clear()
	atmosphere.flash_id=""
	atmosphere.grid_clock=-100000.
	atmosphere.lightning.bolt.hide()

func observe(eye:Vector3,live:bool,sheltered:bool,muted:bool,dt:float,platform:=Vector2.INF):
	var chart_eye:=Vector2(eye.x,eye.z)
	var physical:Vector2=surface_weather.chart.chart_metres(chart_eye)
	if platform.is_finite():physical=ForgeVoyageMap.travel(surface_weather.chart.chart_metres(platform),chart_eye-platform)
	atmosphere.set_observer(physical,eye+global_position)
	surface_weather.update_ground(chart_eye)
	var local:Dictionary=surface_weather.sampled(chart_eye)
	var frozen:bool=local.precipitation_type in ["Sleet","Snow"]
	atmosphere.precipitation.visible=frozen and not sheltered
	rain.visible=not frozen and not sheltered
	if live and surface_weather.world.seconds-surface_weather.ear.cursor>=.25:
		var events:Dictionary=surface_weather.ear.poll(surface_weather.world,physical,eye.y)
		for strike in events.strikes:
			if surface_weather.world.seconds-strike.time<.85:atmosphere.present_strike(strike)
		if not muted:
			for sound_event in events.thunder:
				lightning.play_thunder(atmosphere.host_geometry(sound_event.source),sound_event.distance_m,sound_event.seed)
	var recent:Dictionary=surface_weather.ear.last_flash
	if not recent.is_empty() and recent.id!=atmosphere.flash_id and surface_weather.world.seconds-float(recent.time)<.85:
		atmosphere.present_strike(recent)
	atmosphere._update_frame(dt)
	# Keep the silhouette of nearby timber readable on a moonless watch.
	# Forge supplies a fresh sky irradiance each frame, including lunar and cloud changes.
	var dark := 1.-smoothstep(-.24,-.05,float(atmosphere.celestial.sun.y))
	environment.ambient_light_sky_contribution=1.-.64*dark
	environment.ambient_light_color=Color("#667a91")
	environment.ambient_light_energy=lerpf(environment.ambient_light_energy,maxf(.39,environment.ambient_light_energy),dark)

func water_grid()->ArrayMesh:
	var vertices:=PackedVector3Array()
	var indices:=PackedInt32Array()
	const N=160
	for j in range(N+1):
		for i in range(N+1):
			var x:float=(i-N*.5)/(N*.5)
			var z:float=(j-N*.5)/(N*.5)
			vertices.append(Vector3(x*(70+4000*pow(absf(x),3.6)),0,z*(70+4000*pow(absf(z),3.6))))
			if j<N and i<N:
				var k:=j*(N+1)+i
				indices.append_array([k,k+1,k+N+1,k+1,k+N+2,k+N+1])
	var data:=[];data.resize(Mesh.ARRAY_MAX);data[Mesh.ARRAY_VERTEX]=vertices;data[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

func canopy_mesh()->QuadMesh:
	var tree_mat:=StandardMaterial3D.new();tree_mat.albedo_texture=preload("res://assets/canopy.png");tree_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR;tree_mat.alpha_scissor_threshold=.32;tree_mat.billboard_mode=BaseMaterial3D.BILLBOARD_FIXED_Y;tree_mat.billboard_keep_scale=true;tree_mat.cull_mode=BaseMaterial3D.CULL_DISABLED;tree_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var crown:=QuadMesh.new();crown.size=Vector2.ONE;crown.material=tree_mat;return crown

func coastal_mesh(scene:PackedScene)->Mesh:
	var tree=scene.instantiate()
	var part=tree if tree is MeshInstance3D else tree.find_children("*","MeshInstance3D",true,false)[0]
	var mesh:Mesh=part.mesh
	tree.free()
	return mesh

func plant_group(parent:Node3D,mesh:Mesh,placements:Array,limit:float):
	if placements.is_empty():return
	var instances:=MultiMesh.new()
	instances.transform_format=MultiMesh.TRANSFORM_3D
	instances.mesh=mesh;instances.instance_count=placements.size()
	for i in placements.size():instances.set_instance_transform(i,placements[i])
	var patch=MultiMeshInstance3D.new()
	patch.multimesh=instances;patch.visibility_range_end=limit;parent.add_child(patch)

func stream_at(p:Vector2):
	coast.stream_near(p)
	passage.stream(p,atlas)
	grass.stream(p,atlas,passage)
	stands.stream(p,atlas,passage)
	stream_ports(p)

var pending_ports:Dictionary={}
func stream_ports(p:Vector2):
	var tile=Vector2i((p/96.).floor())
	if tile!=last_tile:
		last_tile=tile
		for id in atlas.ports.size():
			var distance=p.distance_to(atlas.ports[id].p)
			var horizon=3150 if id==3 else 1500
			if harbors.has(id) and distance>horizon+950:
				harbors[id].queue_free();harbors.erase(id)
			elif pending_ports.has(id) and distance>horizon+950:
				pending_ports[id].queue_free();pending_ports.erase(id)
			elif not harbors.has(id) and not pending_ports.has(id) and distance<horizon+700:
				var h=preload("res://harbor.gd").new();add_child(h);h.atlas=atlas;pending_ports[id]=h
				h.hide()
				if distance>horizon:h.prepare(atlas.ports[id],id)
	var deadline:=Time.get_ticks_usec()+2000
	for id in pending_ports.keys():
		var horizon=3150 if id==3 else 1500
		var h=pending_ports[id]
		var urgent:bool=p.distance_to(atlas.ports[id].p)<horizon
		if not urgent and Time.get_ticks_usec()>=deadline:continue
		if not h.collect(urgent):continue
		h.deadline=deadline
		if not h.staged_build:
			h.staged_build=true
			h.build(atlas.ports[id],id,foliage)
		elif not h.completed:h.advance.emit()
		if urgent and not h.completed:
			h.staged_build=false
			h.advance.emit()
		if h.completed:
			h.held.clear()
			harbors[id]=h;pending_ports.erase(id);h.show()

func update_world(t:float,w:float,boat:Vector3,hd:float,speed:float,eye:Vector3,quiet:bool,sailing:=true,inland:=0.,inside:=false,delta:=-1.):
	water.position=Vector3(roundf(eye.x/2)*2,0,roundf(eye.z/2)*2)
	water_mat.set_shader_parameter("wind_chop",wind_sea.chop)
	water_mat.set_shader_parameter("wind_swell",wind_sea.swell)
	water_mat.set_shader_parameter("clock",t);water_mat.set_shader_parameter("weather",w)
	water_mat.set_shader_parameter("vessel",Vector2(boat.x,boat.z));water_mat.set_shader_parameter("aft",Vector2(-sin(hd),cos(hd)));water_mat.set_shader_parameter("way",speed)
	var upwind:=Vector3(sin(wind_bearing),0.,-cos(wind_bearing))
	var local_fall:float=surface_weather.sample(Vector2(eye.x,eye.z)).x
	var solar:float=atmosphere.celestial.sun.y
	var nearest_harbor: Node3D
	var nearest_berth := {}
	var nearest_distance := 1600.
	RenderingServer.global_shader_parameter_set("harbor_dusk",1.-smoothstep(-.095,.085,solar))
	for h in harbors.values():
		h.lamps.illumination(solar,t)
		h.waterfront.sky(solar)
		for berth in h.lamps.berths:
			for wick: OmniLight3D in berth.lights:
				var ds := wick.global_position.distance_squared_to(eye+global_position)
				if ds < nearest_distance:
					nearest_distance=ds
					nearest_berth=berth
					nearest_harbor=h
		if h.position.distance_to(eye)<(700. if h.id==0 else 210.):
			if "world" in surface_weather:
				var date:float=surface_weather.world.utc(t)
				h.civil_hour=fposmod((date+.5)*24.+float(h.atlas.ports[h.id].lon)/15.,24.)
			h.animate(t,eye+global_position)
	if nearest_harbor:
		var wicks := PackedVector4Array()
		var corners := PackedVector2Array()
		for i in 2:
			var lamp: OmniLight3D = nearest_berth.lights[i]
			var pos := lamp.global_position-global_position
			wicks.append(Vector4(pos.x,pos.y,pos.z,lamp.light_energy))
			var corner := nearest_harbor.to_global(nearest_berth.corners[i])-global_position
			corners.append(Vector2(corner.x,corner.z))
		water_mat.set_shader_parameter("berth_wicks",wicks)
		water_mat.set_shader_parameter("pier_corners",corners)
		water_mat.set_shader_parameter("pier_outward",Vector2(nearest_harbor.global_basis.x.x,nearest_harbor.global_basis.x.z))
		water_mat.set_shader_parameter("pier_end",-Vector2(nearest_harbor.global_basis.z.x,nearest_harbor.global_basis.z.z))
	water_mat.set_shader_parameter("berth_lit",nearest_harbor!=null and solar<.085)
	life.update(self,t,delta,eye,hd,sailing,inside,local_fall,solar,quiet)
	var p=Vector2(boat.x,boat.z)
	water_mat.set_shader_parameter("berth",shelter_at)
	var flash:=atmosphere.lightning.radiance
	water_mat.set_shader_parameter("flash_source",atmosphere.lightning.strike_point-global_position)
	water_mat.set_shader_parameter("flash_power",flash)
	var light:=lerpf(.042,1.,smoothstep(-.14,.22,solar))
	rain.sample_at(eye,t,local_fall,-upwind*wind_speed_mps,light)
	water_mat.set_shader_parameter("daylight",light)
	water_mat.set_shader_parameter("sun_height",solar)
	water_mat.set_shader_parameter("sun_dir",sun.global_transform.basis.z)
	# Use the same timed celestial sample and lunar light that illuminate the vessel.
	var moon_direction:Vector3=atmosphere.celestial.moon
	var cloud:float=atmosphere.local_weather.cloud_cover
	var transmission:float=(1.-smoothstep(.32,.99,cloud))*(1.-clampf(local_fall,0.,1.))
	var moon_energy:float=atmosphere.moon.light_energy*transmission*smoothstep(0.,.035,moon_direction.y)
	water_mat.set_shader_parameter("moon_light",Vector4(moon_direction.x,moon_direction.y,moon_direction.z,moon_energy))
	water_mat.set_shader_parameter("airflow",Vector2(-upwind.x,-upwind.z))
	var breeze=get_node_or_null("/root/SimpleGrass")
	if breeze:
		breeze.wind_direction=-upwind;breeze.wind_strength=clampf(wind_speed_mps*.026,.015,.65)
		breeze.set_player_position(eye)
	canopy_leaves.set_shader_parameter("wind_direction",-upwind)
	canopy_leaves.set_shader_parameter("wind_strength",clampf(wind_speed_mps*.012,.015,.29))
	canopy_leaves.set_shader_parameter("wind_speed",clampf(wind_speed_mps*.20,.32,3.65))
	var beach_bed:=float(atlas.mapped_height(Vector2(eye.x,eye.z)))
	var swash:=shore_wash(Vector2(eye.x,eye.z),t,beach_bed)
	sound.surf_gain=(1.-smoothstep(.3,6.,absf(beach_bed)))*clampf(.25+swash*1.9,.0,1.)
	sound.mix_audio(get_process_delta_time() if delta<0. else delta,sailing,inland,inside,speed,wind_speed_mps,local_fall,quiet)

func _exit_tree():
	sound.close()
