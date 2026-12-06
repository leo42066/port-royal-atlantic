class_name ForgeCloudEffect
extends CompositorEffect
## All RenderingDevice allocations and command lists live on the render thread.
const BASE := "res://addons/atmosphere_forge/"
const PASSES := ["cloud","shadow_seed","shadow","temporal","compose","channel"]
const FRACTIONS := [.33,.5,.63,.75,1.0,1.0]
const SHADOW_SIDES := [96,128,192,256,384,4096]
var mutex := Mutex.new()
var pending := {}
var rd: RenderingDevice
var shaders := {}
var pipes := {}
var owned: Array[RID]=[]
var work: Array[RID]=[]
var history: Array[RID]=[]
var guides: Array[RID]=[]
var raw: RID
var far_guide: RID
var near_guide: RID
var shadow_map: RID
var near_shadow_map: RID
var near_shadow_texture := Texture2DRD.new()
var far_shadow_texture := Texture2DRD.new()
var shadow_state := {}
var last_shadow_sun := Vector3.ZERO
var last_shadow_drift := Vector2.ZERO
var shadow_inputs: Array=[]
var visibility_texture := Texture2DRD.new()
var visibility_image: RID
var centre_buffer: RID
var geometry_revision := -1
var last_flash := 0.
var params: RID
var shape_tex: RID
var families_tex: RID
var storm_tex: RID
var shelf_tex: RID
var blue_tex: RID
var grid_tex: RID
var linear: RID
var repeat: RID
var nearest: RID
var dims := Vector2i.ZERO
var frame := 0
var prior := Projection()
var last_eye := Vector3.ZERO
var last_grid := -1
var last_generation := -1
var last_quality := -1
var last_shelf := false
var prior_offset := Vector2.ZERO
var shadow_centre := Vector2.ZERO
var last_drift := Vector2.ZERO
var failed := false
var view_owner := 0
var viewport_stats := Vector2i.ZERO
var shadow_resolution := 0

func _init() -> void:
	effect_callback_type=CompositorEffect.EFFECT_CALLBACK_TYPE_POST_SKY
	access_resolved_color=true
	access_resolved_depth=true

func publish(state: Dictionary) -> void:
	mutex.lock()
	pending=state
	mutex.unlock()

func get_shadow_state() -> Dictionary:
	mutex.lock()
	var result := shadow_state
	mutex.unlock()
	return result

func get_shadow_size() -> int:
	mutex.lock()
	var value := shadow_resolution
	mutex.unlock()
	return value

func get_cloud_size() -> Vector2i:
	mutex.lock()
	var value := viewport_stats
	mutex.unlock()
	return value

func _texture(fmt: int, size: Vector3i, data: PackedByteArray, writable: bool, volume_3d: bool=false) -> RID:
	var f := RDTextureFormat.new()
	f.format=fmt
	f.width=size.x
	f.height=size.y
	f.depth=size.z
	f.texture_type=RenderingDevice.TEXTURE_TYPE_3D if volume_3d else RenderingDevice.TEXTURE_TYPE_2D
	f.usage_bits=RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
	if writable: f.usage_bits|=RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
	var arr: Array[PackedByteArray]=[]
	if not data.is_empty(): arr.append(data)
	return rd.texture_create(f,RDTextureView.new(),arr)

func _init_gpu() -> bool:
	rd=RenderingServer.get_rendering_device()
	if rd==null: return false
	var inc := FileAccess.get_file_as_string(BASE+"render/common.inc")
	for pass_name: String in PASSES:
		var source := RDShaderSource.new()
		source.source_compute=FileAccess.get_file_as_string(BASE+"render/"+pass_name+".comp").replace("// @common",inc)
		source.source_compute=source.source_compute.replace("// @column",FileAccess.get_file_as_string(BASE+"render/shadow_column.inc"))
		var spv := rd.shader_compile_spirv_from_source(source)
		if not spv.compile_error_compute.is_empty():
			push_error(pass_name+" compute: "+spv.compile_error_compute)
			failed=true
			return false
		shaders[pass_name]=rd.shader_create_from_spirv(spv)
		pipes[pass_name]=rd.compute_pipeline_create(shaders[pass_name])
		owned.append_array([shaders[pass_name],pipes[pass_name]])
	var filter := RDSamplerState.new()
	nearest=rd.sampler_create(filter)
	filter.mag_filter=RenderingDevice.SAMPLER_FILTER_LINEAR
	filter.min_filter=RenderingDevice.SAMPLER_FILTER_LINEAR
	linear=rd.sampler_create(filter)
	filter.repeat_u=RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	filter.repeat_v=RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	filter.repeat_w=RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	repeat=rd.sampler_create(filter)
	shape_tex=_texture(RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM,Vector3i(96,96,96),FileAccess.get_file_as_bytes(BASE+"data/shape.bin"),false,true)
	families_tex=_texture(RenderingDevice.DATA_FORMAT_R8G8_UNORM,Vector3i(288,96,288),FileAccess.get_file_as_bytes(BASE+"data/convection.bin"),false,true)
	storm_tex=_texture(RenderingDevice.DATA_FORMAT_R8G8_UNORM,Vector3i(256,120,144),FileAccess.get_file_as_bytes(BASE+"data/thunderhead.bin"),false,true)
	blue_tex=_texture(RenderingDevice.DATA_FORMAT_R8_UNORM,Vector3i(64,64,1),FileAccess.get_file_as_bytes(BASE+"data/blue.bin"),false)
	grid_tex=_texture(RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM,Vector3i(24,24,1),PackedByteArray(),false)
	params=rd.storage_buffer_create((48+22*4)*4)
	centre_buffer=rd.storage_buffer_create(8192*16)
	visibility_image=_texture(RenderingDevice.DATA_FORMAT_R16_SFLOAT,Vector3i(128,64,1),[],true)
	visibility_texture.texture_rd_rid=visibility_image
	owned.append_array([centre_buffer,visibility_image])
	owned.append_array([params,grid_tex,families_tex,storm_tex,blue_tex,shape_tex,linear,repeat,nearest])
	return true

func _resize(size: Vector2i, tier: int, shelf: bool) -> void:
	near_shadow_texture.texture_rd_rid=RID()
	far_shadow_texture.texture_rd_rid=RID()
	_free(work)
	history.clear()
	guides.clear()
	dims=size
	var d := Vector3i(size.x,size.y,1)
	for i in 2:
		history.append(_texture(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,d,[],true))
		guides.append(_texture(RenderingDevice.DATA_FORMAT_R32G32_SFLOAT,d,[],true))
	raw=_texture(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,d,[],true)
	var side: int=SHADOW_SIDES[tier]
	var extent := Vector3i(side,side,1)
	var guide_side:=1025 if tier==5 else 1
	var guide_extent:=Vector3i(guide_side,guide_side,1)
	far_guide=_texture(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,guide_extent,[],true)
	near_guide=_texture(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,guide_extent,[],true)
	work.append_array([far_guide,near_guide])
	shadow_map=_texture(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,extent,[],true)
	near_shadow_map=_texture(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,extent,[],true)
	far_shadow_texture.texture_rd_rid=shadow_map
	near_shadow_texture.texture_rd_rid=near_shadow_map
	work.append_array(history)
	work.append_array(guides)
	work.append_array([raw,shadow_map,near_shadow_map])
	frame=0
	mutex.lock()
	viewport_stats=size
	shadow_resolution=rd.texture_get_format(shadow_map).width
	mutex.unlock()

func _free(ids: Array[RID]) -> void:
	for i in range(ids.size()-1,-1,-1):
		if ids[i].is_valid(): rd.free_rid(ids[i])
	ids.clear()

func _matrix(out: PackedFloat32Array,m: Projection) -> void:
	for v: Vector4 in [m.x,m.y,m.z,m.w]:
		out.append_array(PackedFloat32Array([v.x,v.y,v.z,v.w]))

func _uniform(t: int,b: int, ids: Array) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type=t
	u.binding=b
	for id: RID in ids: u.add_id(id)
	return u

func _sam(b: int, tex: RID, sampler: RID) -> RDUniform:
	return _uniform(RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,b,[sampler,tex])

func _image(b: int, tex: RID) -> RDUniform:
	return _uniform(RenderingDevice.UNIFORM_TYPE_IMAGE,b,[tex])

func _dispatch(pass_name: String, common: Array[RDUniform], extra: Array, size: Vector2i) -> void:
	var bindings := common.duplicate()
	bindings.append_array(extra)
	var set_rid := UniformSetCacheRD.get_cache(shaders[pass_name],0,bindings)
	var list := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list,pipes[pass_name])
	rd.compute_list_bind_uniform_set(list,set_rid,0)
	rd.compute_list_dispatch(list,ceili(size.x/8.),ceili(size.y/8.),1)
	rd.compute_list_end()

func _render_callback(kind: int, data: RenderData) -> void:
	if failed or kind!=effect_callback_type: return
	mutex.lock()
	var state := pending
	mutex.unlock()
	if state.is_empty():return
	var buffers := data.get_render_scene_buffers() as RenderSceneBuffersRD
	if not buffers or buffers.get_view_count()!=1:return
	var full := buffers.get_internal_size()
	if full.x<2 or full.y<2:return
	if not rd and not _init_gpu(): return
	var tier: int=state.tier
	var size := Vector2i(Vector2(full)*float(FRACTIONS[tier]))
	size=size.max(Vector2i.ONE)
	var shelf: bool=state.rows[19].z>1.5
	if shelf and not shelf_tex.is_valid():
		shelf_tex=_texture(RenderingDevice.DATA_FORMAT_R8G8_UNORM,Vector3i(256,100,168),FileAccess.get_file_as_bytes(BASE+"data/sunbreak.bin"),false,true)
		owned.append(shelf_tex)
	if size!=dims or last_quality!=tier:
		_resize(size,tier,shelf)
		last_shelf=shelf
		last_quality=tier
	var sd := data.get_render_scene_data()
	var cam := sd.get_cam_transform()
	var proj := sd.get_cam_projection()
	var gen: int=state.generation
	var owner_id := buffers.get_instance_id()
	var cut := gen!=last_generation or cam.origin.distance_to(last_eye)>800 or view_owner!=owner_id
	view_owner=owner_id
	if state.grid_id!=last_grid or gen!=last_generation:
		rd.texture_update(grid_tex,0,state.grid)
		last_grid=state.grid_id
	var origin_row: Vector4=state.rows[10]
	var offset := Vector2(origin_row.x,origin_row.y)
	var local_eye := Vector2(cam.origin.x,cam.origin.z)*.001
	# Snap in absolute space so resetting the host's floating origin preserves texel centres.
	var centre := (local_eye+offset).round()-offset
	var sun_row: Vector4=state.rows[0]
	var sun_dir := Vector3(sun_row.x,sun_row.y,sun_row.z)
	var wind_row: Vector4=state.rows[4]
	var drift_now := Vector2(wind_row.x,wind_row.y)
	var inputs := [state.grid_id,state.rows[5],state.rows[7].x,state.rows[11].x,state.rows[11].y,state.rows[12],state.rows[19],origin_row.z]
	var texel_km: float=state.rows[20].x/float(SHADOW_SIDES[tier])
	var moved := drift_now.distance_to(last_shadow_drift)>texel_km*.4
	var turned := sun_dir.distance_to(last_shadow_sun)>.0018*clampf(sun_dir.y,.12,1.)
	var refresh: bool=frame==0 or cut or shadow_inputs.is_empty() or (centre+offset).distance_to(shadow_centre)>.001 or (frame%6==0 and (inputs!=shadow_inputs or turned or moved))
	var full_shadow:=frame==0 or shadow_inputs.is_empty() or (centre+offset).distance_to(shadow_centre)>.001 or tier==5
	if refresh:
		shadow_centre=centre+offset
		last_shadow_sun=sun_dir
		last_shadow_drift=drift_now
		shadow_inputs=inputs
	var v := PackedFloat32Array()
	_matrix(v,proj.inverse())
	_matrix(v,Projection(cam))
	_matrix(v,prior)
	var rows: Array=state.rows.duplicate()
	rows[6]=Vector4(rows[6].x,rows[6].y,rows[6].z,0.0 if frame==0 or cut or rows[8].w>.01 or absf(rows[8].w-last_flash)>.008 else rows[6].w)
	rows[7].z=frame%256
	rows[7].w=-1. if full_shadow else float(frame%6)
	rows[9].x=shadow_centre.x-offset.x
	rows[9].y=shadow_centre.y-offset.y
	var drift := Vector2(rows[4].x,rows[4].y)
	var delta_drift := drift-last_drift-(offset-prior_offset)
	prior_offset=offset
	rows[13]=Vector4(delta_drift.x,delta_drift.y,rows[13].z,rows[13].w)
	for row: Vector4 in rows: v.append_array(PackedFloat32Array([row.x,row.y,row.z,row.w]))
	var payload := v.to_byte_array()
	rd.buffer_update(params,0,payload.size(),payload)
	var common: Array[RDUniform]=[_uniform(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER,0,[params]),_sam(1,shape_tex,repeat),_sam(2,grid_tex,repeat),_sam(3,buffers.get_depth_layer(0),nearest),_sam(4,blue_tex,nearest),_sam(10,families_tex,repeat),_sam(11,shelf_tex if rows[19].z>1.5 else storm_tex,linear)]
	last_flash=rows[8].w
	var point_count := int(rows[18].x)
	if point_count>0 and rows[8].w>.0005:
		if geometry_revision!=state.channel_id:
			var point_bytes: PackedByteArray=state.channel_points
			rd.buffer_update(centre_buffer,0,point_bytes.size(),point_bytes)
			geometry_revision=state.channel_id
		_dispatch("channel",common,[_uniform(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER,5,[centre_buffer]),_image(6,visibility_image)],Vector2i(128,ceili(point_count/128.0)))
	var k := frame%2
	if refresh or not full_shadow:
		var side := rd.texture_get_format(shadow_map).width
		if side==4096 and sun_dir.y>.018:
			_dispatch("shadow_seed",common,[_image(5,far_guide),_image(6,near_guide)],Vector2i(1025,1025))
		_dispatch("shadow",common,[_image(5,shadow_map),_image(6,near_shadow_map),_sam(7,far_guide,nearest),_sam(8,near_guide,nearest)],Vector2i(side,side if full_shadow else ceili(side/6.)))
	if refresh or not shadow_state.is_empty():
		mutex.lock()
		shadow_state={"frame":Vector4(centre.x,centre.y,rows[20].x,rows[9].z),"sun":Vector4(sun_dir.x,sun_dir.y,sun_dir.z,1.),"height":Vector4(origin_row.z,rows[5].x,rows[5].y,rows[5].z+rows[5].w)}
		mutex.unlock()
	_dispatch("cloud",common,[_image(5,raw),_image(6,guides[k]),_sam(7,shadow_map,linear)],size)
	_dispatch("temporal",common,[_sam(5,raw,linear),_sam(6,guides[k],nearest),_sam(7,history[1-k],linear),_sam(8,guides[1-k],nearest),_image(9,history[k])],size)
	_dispatch("compose",common,[_sam(5,history[k],linear),_sam(6,guides[k],nearest),_sam(7,shadow_map,linear),_image(8,buffers.get_color_layer(0)),_sam(9,near_shadow_map,linear)],full)
	prior=proj*Projection(cam.affine_inverse())
	last_eye=cam.origin
	last_drift=drift
	last_generation=gen
	frame+=1

func release() -> void:
	enabled=false
	RenderingServer.call_on_render_thread(_dispose)

func _dispose() -> void:
	if rd:
		near_shadow_texture.texture_rd_rid=RID()
		far_shadow_texture.texture_rd_rid=RID()
		visibility_texture.texture_rd_rid=RID()
		_free(work)
		_free(owned)
		rd=null
