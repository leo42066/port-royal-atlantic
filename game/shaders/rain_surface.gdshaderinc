// RG and BA hold the previous and current Atmosphere Forge liquid rain/wetness fields.
global uniform sampler2D voyage_rain_grid : filter_linear, repeat_enable;
global uniform vec4 voyage_surface_time;
global uniform sampler2D voyage_roof_map : filter_linear, repeat_disable;
global uniform vec4 voyage_port_frame;
global uniform vec4 voyage_roof_extent;

vec2 voyage_conditions(vec2 world_xz) {
	vec4 fields = texture(voyage_rain_grid, world_xz * voyage_surface_time.x + vec2(0.5/24.0));
	vec2 sample_at_surface = mix(fields.rg, fields.ba, voyage_surface_time.y) * voyage_surface_time.w;
	return vec2(sample_at_surface.x * smoothstep(.025,.048,sample_at_surface.x),sample_at_surface.y);
}

float sky_exposure(vec2 world_xz) {
	vec2 d = world_xz - voyage_port_frame.xy;
	vec2 axis = voyage_port_frame.zw;
	vec2 local = vec2(dot(d,axis),dot(d,vec2(-axis.y,axis.x)));
	vec2 uv=(local-voyage_roof_extent.xy)/max(voyage_roof_extent.zw,vec2(1.));
	if(any(lessThan(uv,vec2(0.))) || any(greaterThanEqual(uv,vec2(1.)))){return 1.;}
	return texture(voyage_roof_map,uv).r;
}

float impact_hash(vec2 p) {
	vec3 a=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

float ground_noise(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(impact_hash(i),impact_hash(i+vec2(1.,0.)),f.x),
	           mix(impact_hash(i+vec2(0.,1.)),impact_hash(i+vec2(1.)),f.x),f.y);
}

// Four candidate impact centres per octave; the maximum radius fits within this search.
vec2 drop_layer(vec2 point,float clock,float rain,float footprint,float rate) {
	vec2 grid=floor(point), f=fract(point), gradient=vec2(0.);
	for(int z=0;z<2;z++){
		for(int x=0;x<2;x++){
			vec2 off=vec2(float(x),float(z));
			vec2 cell=mod(grid+off,1024.);
			float t=clock*rate+impact_hash(cell);
			float tick=mod(floor(t),1024.*rate);
			vec2 seq=cell+vec2(tick*1.47,tick*.35);
			float chance=impact_hash(seq+12.7);
			vec2 jitter=vec2(impact_hash(seq+5.5),impact_hash(seq+29.7))*.44-.22;
			vec2 d=f-off-jitter;
			float r=length(d), age=fract(t);
			float front=age*.53+.012;
			float lag=front-r;
			float window=smoothstep(-.032,.006,lag)*(1.-smoothstep(.012,.15,lag));
			float amplitude=(1.-smoothstep(.45,1.,age))*smoothstep(0.,.09,age)
				*(1.-smoothstep(.018,.068,footprint))*smoothstep(chance-.045,chance+.045,rain);
			gradient+=d/max(r,.008)*sin(lag*89.+.65)*window*amplitude;
		}
	}
	return gradient;
}

vec2 rain_slopes(vec2 p,float rain,float eye_distance) {
	float footprint=max(length(dFdx(p)),length(dFdy(p)));
	float fade=(1.-smoothstep(10.,34.,eye_distance))*smoothstep(.015,.08,rain);
	if(fade<.001 || footprint>.045){return vec2(0.);}
	vec2 gradient=drop_layer(p*2.3,voyage_surface_time.z,rain,footprint*2.3,1.);
	if(rain>.18){
		gradient+=drop_layer(p*3.25+vec2(17.5,49.),voyage_surface_time.z,rain*.83,footprint*3.25,2.)*.64;
	}
	return gradient*.31*fade;
}

// The host supplies a retention factor for stone, timber, earth or porous shore.
float wet_ground(vec3 world,vec3 surface_up,float response,vec3 camera,mat3 to_view,
                inout vec3 albedo,inout float rough,inout float spec,inout vec3 view_normal) {
	vec2 w=voyage_conditions(world.xz);
	float exposure=sky_exposure(world.xz);
	float wet=w.y*exposure;
	float rain=w.x*exposure;
	float film=clamp(wet*1.7+rain*.25,0.,1.);
	if(film<.002){return 0.;}
	albedo*=mix(1.,.71,film);
	rough=mix(rough,min(rough,.41),film);
	float level=wet*response*.85;
	float flatness=smoothstep(.965,.999,surface_up.y);
	float range=length(camera-world);
	if(level<.012 || flatness<.002 || range>190.){return 0.;}
	vec2 p=world.xz;
	float hollow=.60*ground_noise(p*.43)+.28*ground_noise(p*1.21+13.)+.12*ground_noise(p*3.4);
	float lip=.052+smoothstep(.16,.87,hollow)*.86;
	float pool=smoothstep(lip,lip+.055,level)*flatness*(1.-smoothstep(125.,190.,range));
	if(pool<.001){return 0.;}
	vec2 ring=rain_slopes(p,rain,range);
	vec3 water_normal=normalize(to_view*vec3(ring.x,1.,ring.y));
	view_normal=normalize(mix(view_normal,water_normal,pool));
	albedo=mix(albedo,albedo*.64+vec3(.006,.010,.012),pool);
	rough=mix(rough,.055+rain*.095,pool);
	spec=mix(spec,.52,pool);
	return pool;
}
