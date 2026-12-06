class_name AtmosphereForge
extends Node3D
signal weather_updated(sample: Dictionary)
signal lightning_struck(local_point: Vector3, kind: String)
signal profile_changed(label: String)
## Enable for scenes whose outdoor materials sample the cloud transmission in light().
@export var material_cloud_shadows := false
@export_range(0,1,.01) var cloud_shadow_strength := 1.0
var shadow_receivers: Array[WeakRef]=[]
var receiver_cache := {}
var last_receiver_strength := -1.0
@export var initial_profile: ForgeClimateProfile
@export var world_seed := 1691
@export_enum("Low","Medium","High","Ultra","Cinematic","Native 4K") var quality := 1
@export_range(0,1800,1) var weather_speed := 1.0
@export_range(0,3600,1) var clock_speed := 30.0
@export_range(.1,4,.01) var aerosol := 1.0
@export_range(.15,3,.01) var exposure := 1.0
@export_range(0,1,.01) var erosion := .29
@export_range(-.7,.7,.01) var coverage_bias := 0.
@export_range(.25,3,.01) var layer_height_scale := 1.
@export_range(.25,3,.01) var layer_depth_scale := 1.
@export_range(0,3,.01) var fog_multiplier := 1.
@export_range(15,160,.5) var view_distance_km := 85.
@export_range(0,2,.01) var wetness_response := 1.
@export_range(0,3,.01) var wind_multiplier := 1.
@export_range(0,1,.01) var secondary_cover := .23
@export_range(0,1,.01) var history_weight := .78
@export var audio_enabled := true
@export_range(-60,0,1) var audio_db := -10.
const LAYERS := [Vector2(1.05,2.7),Vector2(.75,1.35),Vector2(.42,.85),Vector2(2.7,1.65),Vector2(2.1,2.1),Vector2(6.8,1.4),Vector2(6.1,1.1),Vector2(5.9,1.0),Vector2(.64,3.7),Vector2(.91,9.4)]
const STEPS := [32,54,78,116,200,200]
const LIGHT_STEPS := [3,4,6,8,11,11]
const OPTIONS := ["quality","weather_speed","clock_speed","aerosol","exposure","erosion","coverage_bias","layer_height_scale","layer_depth_scale","fog_multiplier","view_distance_km","wetness_response","wind_multiplier","secondary_cover","history_weight","cloud_shadow_strength","audio_enabled","audio_db"]
var catalog := ForgePresetCatalog.load_all()
var weather := ForgeRegionalWeather.new()
var sky_material := ShaderMaterial.new()
var space := WorldEnvironment.new()
var env := Environment.new()
var sun := DirectionalLight3D.new()
var moon := DirectionalLight3D.new()
var lightning := ForgeLightning.new()
var channel_texture_bound := false
## Enable only for a host that uses an opaque ocean at sea level.
@export var reflect_offshore_clouds_on_sea := false
var precipitation := ForgePrecipitation.new()
var ambience := ForgeAmbience.new()
var effect := ForgeCloudEffect.new()
var jd := 0.0
var debt := 0.0
var generation := 0
var grid := PackedByteArray()
var grid_revision := 0
var origin_offset := Vector3.ZERO
var drift := Vector2.ZERO
var local_weather := {}
var celestial := {}
var simulation_ms := 0.
var notify_time := 0.
var sky_time := 1.
var elapsed_real := 0.
var last_sky_dir := Vector3.ZERO
var ground_height := Callable()
var fog_sample_height := 0.
var _eye := Vector3.ZERO

## Assign before adding to the scene. A null voyage preserves laboratory clock ownership.
var voyage:ForgeVoyageWeather
var observer_metres:=Vector2.ZERO
var observer_scene:=Vector3.ZERO
var local_light:=0.
var review_sky_event:="" # Visual QA override. Empty for normal navigation.
var host_space:WorldEnvironment
var host_sun:DirectionalLight3D
var host_moon:DirectionalLight3D
var previous_sky_state:Dictionary={}
var host_profile:=ForgeClimateProfile.new()
var last_cell:=""
var flash_id:=""
var flash_event:Dictionary={}
var visual_clock:=-1.
var grid_anchor:=Vector2i(9999999,9999999)
var grid_clock:=-100000.
var grid_storm_revision:=-1

# Physical scene-local cloud motion. Integrate with the simulation clock so a
# wind shift late in a voyage cannot move the whole sky by hours of travel.
var render_center:=Vector2.ZERO
var render_anchor:=Vector2.INF
var anchor_image:=Vector2.ZERO
var drift_time:=-1.e20
var drift_east:=0.
var drift_south:=0.

func set_observer(physical_xz:Vector2,local_eye:Vector3)->void:
	if not render_anchor.is_finite():
		render_anchor=physical_xz
		anchor_image=Vector2(ForgeVoyageMap.near_x(physical_xz.x,0.),physical_xz.y)
	var shift:=ForgeVoyageMap.relative(physical_xz,render_anchor)
	if shift.length()>240000.:
		render_anchor=physical_xz
		anchor_image=Vector2(ForgeVoyageMap.near_x(physical_xz.x,0.),physical_xz.y)
		shift=Vector2.ZERO
		drift_time=-1.e20
		grid_clock=-1.e20
		generation+=1
	render_center=anchor_image+shift
	if shift.length()>12000.:
		render_anchor=physical_xz
		anchor_image=render_center
	observer_metres=physical_xz
	observer_scene=local_eye

func host_geometry(point:Vector3)->Vector3:
	var delta:=ForgeVoyageMap.relative(Vector2(point.x,point.z),observer_metres)
	return Vector3(delta.x+observer_scene.x,point.y-origin_offset.y,delta.y+observer_scene.z)

func present_strike(event:Dictionary)->void:
	if not voyage or event.is_empty() or event.id==flash_id:return
	flash_id=event.id
	flash_event=event.duplicate(true)
	lightning.rng.seed=event.variation_seed
	lightning.fire(observer_scene,host_geometry(event.source),event.kind,host_geometry(event.end))
	lightning.amplitude*=event.energy

# Visual cell ownership is independent of wind, precipitation and lightning.
# Retire the previous volume before adopting a different identity.
var visible_cell:Dictionary={}
var envelope:=0.
var visual_weight:=0.
var first_view:=true
func reset_cell():
	render_anchor=Vector2.INF
	drift_time=-1.e20
	grid_clock=-1.e20
	first_view=true
	visible_cell={}
	envelope=0.
	visual_weight=0.

func follow_cell(candidate:Dictionary,dt:float):
	var target:=0.
	if not candidate.is_empty():
		var range_m:float=ForgeVoyageMap.relative(candidate.center,observer_metres).length()
		var retained:bool=candidate.get("id","")==visible_cell.get("id","") and envelope>0.
		target=1. if range_m<(47000. if retained else 45500.) and candidate.strength>(.065 if retained else .095) else 0.
	if envelope<=0. or candidate.get("id","")==visible_cell.get("id",""):
		visible_cell=candidate.duplicate()
	else:
		target=0.
	envelope=target if first_view else move_toward(envelope,target,clampf(dt,0.,.25)/12.)
	first_view=false
	visual_weight=smoothstep(0.,1.,envelope)

var job:Dictionary={}
var former:=PackedByteArray()
var target_grid:=PackedByteArray()
var change_time:=0.
var blend_t:=-1.
func _voyage_grid()->void:
	var anchor:=Vector2i((render_center/8000.).floor())
	var reset:=target_grid.is_empty() or absf(voyage.seconds-grid_clock)>30. or (anchor-grid_anchor).length()>2.
	if reset or (job.is_empty() and (anchor!=grid_anchor or absf(voyage.seconds-grid_clock)>=8. or grid_storm_revision!=voyage.storms.revision)):
		grid_anchor=anchor;grid_clock=voyage.seconds;grid_storm_revision=voyage.storms.revision
		job=voyage.storms.cloud_start(anchor,weather.N,8000.,voyage.seconds,voyage.pressure,observer_metres,render_center)
	if not job.is_empty():
		voyage.storms.cloud_rows(job,weather.N*weather.N if reset else weather.N)
		if job.cursor>=weather.N*weather.N:
			target_grid=job.bytes;former=grid.duplicate()
			job={};change_time=elapsed_real;blend_t=-1.
			if reset:
				grid=target_grid.duplicate();grid_revision+=1;blend_t=1.
	var weight=smoothstep(0.,6.,elapsed_real-change_time)
	if blend_t<1. and (weight-blend_t>=.025 or weight>=1.):
		blend_t=weight
		# Publish a new immutable buffer for the render thread.
		var blended:=former.duplicate()
		for i in blended.size():blended[i]=roundi(lerpf(former[i],target_grid[i],weight))
		if grid!=blended:grid=blended;grid_revision+=1

var reading:Dictionary={}
var cloud_light:Dictionary={}
var reading_at:=Vector2.INF
var reading_clock:=-INF
func sky_reading(dt:float)->Dictionary:
	if not voyage:return sample_environment(_eye)
	var jump:=absf(voyage.seconds-reading_clock)>2. or reading_at.distance_to(observer_metres)>1500.
	if jump or absf(voyage.seconds-reading_clock)>=.15:
		reading=sample_environment(_eye);reading_clock=voyage.seconds;reading_at=observer_metres
	var result:=reading.duplicate()
	for k in ["cloud_cover","precipitation","instability","humidity","fog"]:
		if reading.has(k):
			var raw:float=reading[k]
			cloud_light[k]=raw if jump else lerpf(cloud_light.get(k,raw),raw,1.-exp(-dt/1.7))
			result[k]=cloud_light[k]
	return result

func _ready() -> void:
	name="AtmosphereForge"
	sky_material.shader=preload("res://addons/atmosphere_forge/render/atmosphere.gdshader")
	sky_material.set_shader_parameter("columns",load("res://addons/atmosphere_forge/data/columns.png"))
	sky_material.set_shader_parameter("radiance_shape",load("res://addons/atmosphere_forge/data/radiance_shape.png"))
	var catalogue:=FileAccess.get_file_as_bytes("res://addons/atmosphere_forge/data/stellar_cells.bin")
	var directions:=Image.create_from_data(512,catalogue.size()/(512*16),false,Image.FORMAT_RGBAF,catalogue)
	sky_material.set_shader_parameter("stellar_cells",ImageTexture.create_from_image(directions))
	sky_material.set_shader_parameter("galactic_glow",load("res://addons/atmosphere_forge/data/galactic_glow.png"))
	sky_material.set_shader_parameter("lunar_albedo",load("res://addons/atmosphere_forge/data/lunar_albedo.png"))
	sky_material.set_shader_parameter("lunar_relief",load("res://addons/atmosphere_forge/data/lunar_relief.png"))
	var sky := Sky.new()
	sky.sky_material=sky_material
	sky.radiance_size=Sky.RADIANCE_SIZE_64
	sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	env.sky=sky
	env.background_mode=Environment.BG_SKY
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_white=6.
	env.fog_enabled=true
	env.fog_sky_affect=0.
	env.fog_aerial_perspective=.35
	env.fog_light_energy=.58
	if host_space:
		space.free()
		space=host_space
		previous_sky_state={"environment":space.environment,"compositor":space.compositor}
		if space.environment:
			var sky_resource:=env.sky
			env=space.environment.duplicate()
			env.sky=sky_resource;env.background_mode=Environment.BG_SKY
	space.environment=env
	var compositor := Compositor.new()
	var existing:Array[CompositorEffect]=[]
	if space.compositor:existing.assign(space.compositor.compositor_effects)
	if RenderingServer.get_current_rendering_method()=="forward_plus":existing.append(effect)
	compositor.compositor_effects=existing
	space.compositor=compositor
	if not host_space:add_child(space)
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=2600.
	if host_sun:sun.free();sun=host_sun
	else:add_child(sun)
	if host_moon:moon.free();moon=host_moon
	else:add_child(moon)
	add_child(lightning)
	add_child(precipitation)
	add_child(ambience)
	lightning.discharge.connect(_discharge)
	get_tree().process_frame.connect(_sync_shadow_receivers)
	apply_profile(initial_profile if initial_profile else catalog[1])
	_update_frame(0.)

func apply_profile(profile: ForgeClimateProfile) -> void:
	if voyage and weather.profile!=null:
		push_warning("Hosted conditions use voyage.conditions_preference() or storms.set_probability().")
		return
	weather.reset(profile,world_seed)
	jd=ForgeAstronomy.julian(profile.year,profile.month,profile.day,profile.solar_hour-profile.longitude/15.)
	debt=0.;drift=Vector2.ZERO
	lightning.rng.seed=world_seed
	lightning.delay=4.
	lightning.clear_flash()
	ambience.clear_events()
	generation+=1
	sky_time=1.
	_refresh_grid()
	profile_changed.emit(profile.label)

func _refresh_grid() -> void:
	grid=PackedByteArray()
	grid.resize(weather.water.size()*4)
	for i in weather.water.size():
		var w := weather.water[i]
		for j in 4: grid[4*i+j]=roundi(clampf(w[j],0,1)*255)
	grid_revision+=1

func register_cloud_shadow_receiver(material: ShaderMaterial) -> void:
	for item in shadow_receivers:
		if item.get_ref()==material:return
	shadow_receivers.append(weakref(material))
	receiver_cache={}

func _sync_shadow_receivers() -> void:
	if shadow_receivers.is_empty():return
	var state := effect.get_shadow_state()
	var strength := cloud_shadow_strength if material_cloud_shadows else 0.
	if state.is_empty() or (state==receiver_cache and is_equal_approx(last_receiver_strength,strength)):return
	for i in range(shadow_receivers.size()-1,-1,-1):
		var mat: ShaderMaterial=shadow_receivers[i].get_ref()
		if not mat:
			shadow_receivers.remove_at(i)
			continue
		mat.set_shader_parameter("af_shadow_far",effect.far_shadow_texture)
		mat.set_shader_parameter("af_shadow_near",effect.near_shadow_texture)
		mat.set_shader_parameter("af_shadow_frame",state.frame)
		mat.set_shader_parameter("af_shadow_sun",state.sun)
		mat.set_shader_parameter("af_shadow_height",state.height)
		mat.set_shader_parameter("af_shadow_strength",strength)
	receiver_cache=state
	last_receiver_strength=strength

func _process(dt: float) -> void:
	_update_frame(dt)

func _update_frame(dt: float) -> void:
	elapsed_real+=dt
	if voyage:jd=voyage.utc(voyage.seconds)
	else:jd+=dt*clock_speed/86400.
	var cam := get_viewport().get_camera_3d()
	if voyage:
		_eye=observer_scene
		origin_offset.x=render_center.x-_eye.x;origin_offset.z=render_center.y-_eye.z
	elif cam: _eye=cam.global_position
	var p := weather.profile
	var absolute := _eye+origin_offset
	celestial=voyage.sky_at(observer_metres,voyage.seconds) if voyage else ForgeAstronomy.evaluate(jd,p.latitude,p.longitude)
	weather.daily_phase=fposmod(jd+.5+p.longitude/360.,1.)
	weather.season=sin(TAU*(jd-2451623.5)/365.2422)*sin(deg_to_rad(p.latitude))
	if not voyage:debt+=dt*weather_speed
	var start := Time.get_ticks_usec()
	var n := 0
	while debt>=weather.STEP and n<8:
		weather.tick()
		debt-=weather.STEP
		n+=1
	if n>0:
		_refresh_grid()
		simulation_ms=(Time.get_ticks_usec()-start)*.001/n
	local_weather=sky_reading(dt)
	var sim_dt := dt*weather_speed
	if voyage:
		p=host_profile
		follow_cell(local_weather.cell,dt)
		var cell:=visible_cell
		p.isolated_thunderhead=visual_weight>0.
		p.genus=9 if p.isolated_thunderhead else 0
		p.broken_shelf=p.isolated_thunderhead and cell.shelf
		var id:String=cell.id if p.isolated_thunderhead else ""
		last_cell=id
		sim_dt=0.
		var u:Vector3=local_weather.sustained_vector_ms
		var motion_dt:float=voyage.seconds-drift_time
		if motion_dt<0. or motion_dt>900.:
			drift_east=0.
			drift_south=0.
			motion_dt=0.
		drift_east+=u.x*motion_dt*.001
		drift_south+=u.z*motion_dt*.001
		drift=Vector2(drift_east,drift_south)
		drift_time=voyage.seconds
		if p.isolated_thunderhead:p.storm_offset_km=(render_center+ForgeVoyageMap.relative(cell.center,observer_metres))*.001-drift*.38
		if RenderingServer.get_current_rendering_method()=="forward_plus":
			_voyage_grid()
	var wind: Vector3=local_weather.wind_ms
	var background_wind := weather.profile.wind_ms*wind_multiplier
	drift+=background_wind*sim_dt*.001
	if ground_height.is_valid(): fog_sample_height=ground_height.call(Vector2(_eye.x,_eye.z))
	lightning.cell_scale=2.9 if p.isolated_thunderhead else 1.0
	lightning.cell_center=Vector3(p.storm_offset_km.x*1000.+drift.x*380.,0.,p.storm_offset_km.y*1000.+drift.y*380.)-origin_offset
	lightning.terrain_hit=ground_height
	var cloud_base_km: float=.24 if p.isolated_thunderhead and p.broken_shelf else LAYERS[p.genus].x
	lightning.cloud_base_local=cloud_base_km*layer_height_scale*1000.-origin_offset.y
	lightning.sea_level_local=-origin_offset.y
	if not channel_texture_bound and effect.get_cloud_size().x>0:
		lightning.material.set_shader_parameter("channel_visibility",effect.visibility_texture)
		channel_texture_bound=true
	if voyage:
		lightning.age=voyage.seconds-float(flash_event.get("time",-100.))
		lightning._illuminate(clampf(voyage.seconds-visual_clock,.001,.08))
		if not flash_event.is_empty() and (flash_event.kind==2 or ForgeVoyageMap.relative(Vector2(flash_event.source.x,flash_event.source.z),observer_metres).length()>24000.):lightning.bolt.hide()
		if not flash_event.is_empty() and lightning.age<1.:
			var source_local:=host_geometry(flash_event.source)
			var delta:=source_local-lightning.bolt.position
			lightning.rebase(-delta)
		visual_clock=voyage.seconds
	else:lightning.update(dt,_eye,weather,origin_offset,sim_dt)
	local_weather.illumination=.012+.76*smoothstep(-.15,.35,celestial.sun.y)+lightning.radiance
	precipitation.update(_eye,local_weather)
	ambience.state=local_weather;ambience.active=audio_enabled;ambience.gain_db=audio_db
	var ss: Vector3=celestial.sun
	var mm: Vector3=celestial.moon
	var direct := ForgeAstronomy.sunlight(ss.y,aerosol)
	var shelf_sunset := p.isolated_thunderhead and p.broken_shelf
	var marine_weight := (1.-smoothstep(.13,.33,ss.y))*smoothstep(-.08,-.008,ss.y) if shelf_sunset else 0.
	if voyage:marine_weight*=visual_weight
	direct=direct.lerp(direct*Color(1.0,.69,.40),marine_weight)
	var daylight := smoothstep(-.035,.08,ss.y)
	var lunar: float=celestial.phase*smoothstep(-.02,.12,mm.y)*(.035 if ss.y<0 else .001)
	_point(sun,ss)
	_point(moon,mm)
	sun.light_color=direct
	sun.light_energy=1.95*daylight*(1.-local_weather.cloud_cover*.14)*(1.-.88*local_weather.precipitation)
	moon.light_color=Color(.79,.84,.91)
	moon.light_energy=lunar*.55
	sky_time+=dt
	if sky_time>.16 or ss.distance_to(last_sky_dir)>.03:
		sky_time=0.;last_sky_dir=ss
		sky_material.set_shader_parameter("sun_dir",ss)
		sky_material.set_shader_parameter("storm_envelope",visual_weight if voyage else 1.)
		sky_material.set_shader_parameter("maritime_sunset",(2.0 if p.broken_shelf else 1.0) if p.isolated_thunderhead else 0.0)
		sky_material.set_shader_parameter("moon_dir",mm)
		sky_material.set_shader_parameter("lunar_to_world",celestial.lunar_axes)
		sky_material.set_shader_parameter("lunar_sine_radius",celestial.lunar_sine_radius)
		sky_material.set_shader_parameter("world_to_equator",celestial.equator.transposed())
		sky_material.set_shader_parameter("altitude_km",maxf(.001,absolute.y*.001))
		sky_material.set_shader_parameter("aerosol",aerosol)
		sky_material.set_shader_parameter("cloud_fraction",clampf(local_weather.cloud_cover+coverage_bias,0,1))
		sky_material.set_shader_parameter("cloud_origin",(Vector2(absolute.x,absolute.z)*.001-drift))
		sky_material.set_shader_parameter("solar_color",Vector3(direct.r,direct.g,direct.b))
		sky_material.set_shader_parameter("cloud_base",(LAYERS[0].x if voyage else cloud_base_km)*layer_height_scale)
	if voyage:
		var c:Dictionary=visible_cell
		var centre:=Vector2.ZERO if c.is_empty() else ForgeVoyageMap.relative(c.center,observer_metres)*.001
		var rad:=Vector2.ONE if c.is_empty() else Vector2(c.radius)*.001
		var glow:=Vector3.UP if flash_event.is_empty() else (host_geometry(flash_event.source)-observer_scene).normalized()
		sky_material.set_shader_parameter("host_sky",true)
		sky_material.set_shader_parameter("fallback_clouds",RenderingServer.get_current_rendering_method()!="forward_plus")
		sky_material.set_shader_parameter("cell_shape",Vector4(centre.x,centre.y,rad.x,rad.y))
		sky_material.set_shader_parameter("cell_energy",Vector2(0.,0.) if c.is_empty() else Vector2(c.strength*visual_weight,float(c.wet)))
		sky_material.set_shader_parameter("flash_lobe",Vector4(glow.x,glow.y,glow.z,lightning.radiance))
		sky_material.set_shader_parameter("port_glow",local_light)
		sky_material.set_shader_parameter("lunar_flux",celestial.phase*maxf(0.,mm.y))
		var special:=night_event()
		sky_material.set_shader_parameter("night_event",special)
		sky_material.set_shader_parameter("auroral_pole",1. if celestial.latitude>=0. else -1.)
		sky_material.set_shader_parameter("curtain_clock",fposmod(voyage.seconds,43200.))
	var twilight := smoothstep(-.23,.17,ss.y)
	var ambient: Vector3= Vector3(.28,.38,.53)*(1.-.64*local_weather.precipitation)*twilight*(.6+.4*maxf(0,ss.y))+Vector3(.004,.006,.009)*(lunar*20+.06)
	ambient=ambient.lerp(ambient*Vector3(.93,.72,.62),marine_weight)
	env.tonemap_exposure=exposure
	env.ambient_light_energy=lerpf(.08,1.0,twilight)*(1.-local_weather.precipitation*.45)
	var fog: float=local_weather.fog
	env.fog_density=.000052*aerosol+.00011*local_weather.precipitation
	env.fog_height=fog_sample_height+6.
	env.fog_height_density=.00012
	env.fog_light_color=Color(ambient.x+.16*daylight,ambient.y+.16*daylight,ambient.z+.16*daylight)
	env.fog_sun_scatter=.08
	var h: Vector2=LAYERS[p.genus]
	if p.isolated_thunderhead and p.broken_shelf:
		h=Vector2(.24,5.6)
	var h0 := h.x*layer_height_scale
	var h1: float= h.y*layer_depth_scale*(1.+(.25*local_weather.instability if p.genus==9 else 0.))
	if p.isolated_thunderhead and p.broken_shelf:
		h1=h.y*layer_depth_scale
	if voyage and p.isolated_thunderhead:
		h1*=lerpf(.28,1.,visible_cell.growth)
	var upper_base := maxf(h0+h1+.48,5.4)
	var upper_genus := 7 if p.genus in [3,5] else 5
	var fl := lightning.strike_point*.001
	var q := clampi(quality,0,5)
	var rows := [Vector4(ss.x,ss.y,ss.z,1.9*daylight),Vector4(mm.x,mm.y,mm.z,lunar),Vector4(direct.r,direct.g,direct.b,3.65),Vector4(ambient.x,ambient.y,ambient.z,aerosol),Vector4(drift.x,drift.y,wind.x,wind.z),Vector4(h0,h1,upper_base,1.05),Vector4(STEPS[q],LIGHT_STEPS[q],view_distance_km,history_weight),Vector4(p.genus,fog,0,generation),Vector4(fl.x,fl.y,fl.z,lightning.radiance*1.52),Vector4(0,0,54,0.),Vector4(origin_offset.x*.001,origin_offset.z*.001,origin_offset.y*.001,1),Vector4(coverage_bias,erosion,fog_multiplier,local_weather.humidity),Vector4(upper_genus,secondary_cover,.65,1.),Vector4.ZERO]
	for node_m: Vector3 in lightning.anchors:
		rows.append(Vector4(node_m.x*.001,node_m.y*.001,node_m.z*.001,0.))
	rows.append(Vector4(lightning.centres.size()/16,lightning.event_kind,local_weather.precipitation,elapsed_real))
	rows.append(Vector4(p.storm_offset_km.x,p.storm_offset_km.y,(2.0 if p.broken_shelf else 1.0) if p.isolated_thunderhead else 0.0,1.0 if reflect_offshore_clouds_on_sea else 0.0))
	if voyage and p.isolated_thunderhead:
		rows[13].z=visible_cell.strength
		rows[13].w=1.+float(visible_cell.wet)
	if voyage and not p.isolated_thunderhead:rows[19].w=-smoothstep(.12,.78,local_weather.precipitation)
	rows.append(Vector4(8.,clampf(cloud_shadow_strength,0.,1.),float(material_cloud_shadows),(fog_sample_height+origin_offset.y)*.001))
	rows.append(Vector4(visual_weight if voyage else 1.,LAYERS[0].x*layer_height_scale,LAYERS[0].y*layer_depth_scale,-smoothstep(.12,.78,local_weather.precipitation)))
	effect.publish({"channel_id":lightning.channel_id,"channel_points":lightning.centres,"tier":q,"generation":generation,"grid_id":grid_revision,"grid":grid,"rows":rows})
	notify_time+=dt
	if notify_time>=.25:
		notify_time=0.
		weather_updated.emit(local_weather.duplicate())

func night_event()->Vector3:
	var t:=voyage.seconds
	var slot:=floori(t/45.)
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector2i(voyage.seed_value,slot))
	var stamp:=rng.randf_range(1.,43.)
	var day:=floori(jd)
	var shower:=posmod(hash(Vector2i(voyage.seed_value,day)),86)==0
	var occurs:=rng.randf() < (.80 if shower else .054)
	var meteor:=t-slot*45.-stamp if occurs else -1.
	var lat:float=absf(celestial.latitude)
	var activity:=posmod(hash(Vector2i(day,voyage.seed_value+17)),920)
	var polar:=smoothstep(48.,67.,lat)*(1.-.55*smoothstep(71.,90.,lat))
	var aurora:=smoothstep(36.,52.,lat) if activity==0 else clampf(polar-float(activity)/285.,0.,1.)
	if review_sky_event=="meteor":meteor=fmod(t,3.)-.4
	if review_sky_event=="shower":meteor=fmod(t,1.55)-.2;shower=true
	if review_sky_event=="aurora":aurora=smoothstep(36.,48.,lat)
	return Vector3(meteor,aurora,float(shower))

func _point(light: DirectionalLight3D, dir: Vector3) -> void:
	light.global_basis=Basis.looking_at(-dir,Vector3.FORWARD if absf(dir.y)>.998 else Vector3.UP)

func sample_environment(local_position: Vector3) -> Dictionary:
	if voyage:
		var physical:=ForgeVoyageMap.travel(observer_metres,Vector2(local_position.x-observer_scene.x,local_position.z-observer_scene.z))
		return voyage.sample(physical,voyage.seconds,maxf(0.,local_position.y+origin_offset.y))
	var w := weather.sample(local_position+origin_offset,minf(debt,weather.STEP))
	w.wind_ms*=wind_multiplier
	w.sustained_ms*=wind_multiplier
	w.gust_ms*=wind_multiplier
	w.fog=clampf(w.fog*fog_multiplier,0,1)
	w.visibility_m=3.912/(.000055*aerosol+w.fog*w.fog*.0036+w.precipitation*.0016)
	w.wetness=clampf(w.wetness*wetness_response,0,1)
	w.julian_day=jd
	w.solar_hour=fposmod(jd+.5+weather.profile.longitude/360.,1.)*24.
	return w

func get_wind(local_position: Vector3) -> Vector3:
	return sample_environment(local_position).wind_ms

func _discharge(point: Vector3,kind: String,sound_seed: int) -> void:
	if not voyage:ambience.strike(point,_eye,sound_seed,local_weather.get("temperature_c",20.))
	lightning_struck.emit(point,kind)

func rebase(removed_from_world: Vector3) -> void:
	origin_offset+=removed_from_world
	lightning.rebase(removed_from_world)
	for roll: Dictionary in ambience.pending_rolls: roll.point-=removed_from_world
	for player in ambience.get_children():
		if player is AudioStreamPlayer3D: player.position-=removed_from_world
	precipitation.particles.restart()
	generation+=1

func _exit_tree() -> void:
	if get_tree().process_frame.is_connected(_sync_shadow_receivers):
		get_tree().process_frame.disconnect(_sync_shadow_receivers)
	for ref in shadow_receivers:
		var mat: ShaderMaterial=ref.get_ref()
		if mat:
			mat.set_shader_parameter("af_shadow_sun",Vector4(0.,1.,0.,0.))
			mat.set_shader_parameter("af_shadow_far",null)
			mat.set_shader_parameter("af_shadow_near",null)
	if host_space and is_instance_valid(host_space):
		host_space.environment=previous_sky_state.get("environment");host_space.compositor=previous_sky_state.get("compositor")
	effect.release()

func save_snapshot(path: String) -> Error:
	return ForgeArchive.write(self,path)

func load_snapshot(path: String) -> Error:
	return ForgeArchive.restore(self,path)
