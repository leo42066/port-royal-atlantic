shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
global uniform vec3 chart_origin;
#include "res://shaders/rain_surface.gdshaderinc"
uniform vec2 berth;
#include "res://terrain/elevation.gdshaderinc"
uniform float clock;
uniform float weather;
uniform vec4 berth_wicks[2];
uniform bool berth_lit = false;
uniform vec2 pier_outward;
uniform vec2 pier_end;
uniform vec2 pier_corners[2];
uniform vec3 flash_source;
uniform float flash_power;
uniform vec2 vessel;
uniform bool open_shallop=false;
uniform mat4 shallop_from_world;
uniform vec2 aft;
uniform float way;
varying vec3 pos;
float chart_height(vec2 world_xz){
    return terrain_elevation(world_xz);
}
// Use the same depth envelope in sea_world.wave() for floating hulls.
float shoaling(float height){
    return smoothstep(-.12,3.5,-height);
}
float shelter(vec2 p){
    return .22+.78*smoothstep(22.,150.,distance(p,berth));
}
uniform vec4 wind_chop;
uniform vec4 wind_swell;
uniform float hull_widths[25];
uniform float hull_length;
// Refraction of wave trains by slowly varying spatial phase. Return
// displacement and analytic x/z derivatives together, in chart metres.
vec3 sea_state(vec2 p){
	vec2 k=vec2(.023,-.019), l=vec2(.015,.027);
	float u=dot(p,k), v=dot(p,l);
	vec2 q=p+vec2(13.*sin(u)+7.*sin(v),11.*sin(v)-6.*sin(u));
	vec2 A=vec2(.095,.031),B=vec2(-.028,.112),C=vec2(.041,.012),D=vec2(-.016,.046);
	float a=dot(q,A),b=dot(q,B),c=dot(q,C),d=dot(q,D);
	vec4 sw=vec4(a-clock*.99,a+clock*.99+.4,b-clock*1.07,b+clock*1.07+.8);
	vec4 lw=vec4(c-clock*.65,c+clock*.65+1.,d-clock*.69,d+clock*.69-.6);
	float h=.11*sin(c+clock*.56)+.045*sin(b+clock*.94)+.50*dot(wind_chop,sin(sw))+.79*dot(wind_swell,sin(lw));
	vec4 x=.50*wind_chop*cos(sw),y=.79*wind_swell*cos(lw);
	vec2 g=A*(x.x+x.y)+B*(x.z+x.w+.045*cos(b+clock*.94))+C*(y.x+y.y+.11*cos(c+clock*.56))+D*(y.z+y.w);
	vec2 gradient=g+dot(g,vec2(13.,-6.))*cos(u)*k+dot(g,vec2(7.,11.))*cos(v)*l;
	return shelter(p)*vec3(h,gradient);
}
float swell(vec2 p){return sea_state(p).x;}
float runup(vec2 p,float bed){
	if(bed < -4. || bed>.4)return 0.;
	float strength=.10+.15*min(1.5,dot(wind_swell,vec4(1.)));
	float phase=clock*.87+bed*2.2+.7*sin(p.x*.016+p.y*.021);
	return shelter(p)*strength*(1.-smoothstep(.3,4.,-bed))*(sin(phase)+.22*sin(phase*2.-.7));
}
void vertex(){
    pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz+chart_origin.xyz;
    float bed=chart_height(pos.xz);
    VERTEX.y+=swell(pos.xz)*shoaling(bed)+runup(pos.xz,bed);
    pos.y=VERTEX.y;
}
// Wave displacement matches the hull sampler. UnionBytes normal, distortion, foam
// and caustic maps provide the optical detail between the displacement vertices.
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D flow_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_map : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray caustics : filter_linear_mipmap, repeat_enable;
uniform sampler2D scene_color : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec2 surface_drift_metres = vec2(0.0);
uniform vec2 airflow=vec2(1.,0.);
uniform vec3 sun_dir=vec3(.4,.7,.5);
uniform vec4 moon_light=vec4(0.,-1.,0.,0.); // world direction and transmitted lunar energy
uniform float daylight=1.;
uniform float sun_height=1.;
uniform bool reflect_harbor=true;

vec3 view_position(vec2 uv,float d,mat4 ip) {
	return (ip[3].xyz + ip[0].xyz*(uv.x*2.-1.) + ip[1].xyz*(uv.y*2.-1.) + ip[2].xyz*mix(CLIP_SPACE_FAR,1.,d)) /
		(ip[3].w + ip[2].w*mix(CLIP_SPACE_FAR,1.,d));
}
vec3 harbor_reflection(vec3 vp,vec3 ray,vec3 sky,mat4 proj,mat4 ip) {
	float travel=.12;
	float last_difference=-1.;
	vec3 result=sky;
	for(int i=0;i<22;i++){
		travel+=.28+travel*.255;
		vec3 at=vp+ray*travel;
		if(at.z>-.1){break;}
		vec4 clip=proj*vec4(at,1.);vec2 uv=clip.xy/clip.w*.5+.5;
		if(any(lessThan(uv,vec2(.003))) || any(greaterThan(uv,vec2(.997)))){break;}
		float raw=textureLod(scene_depth,uv,0.).r;
		float diff=view_position(uv,raw,ip).z-at.z;
		if(raw>.00001 && diff>=0. && last_difference<0. && diff<1.1+travel*.18){
			float edge=smoothstep(.005,.095,min(min(uv.x,1.-uv.x),min(uv.y,1.-uv.y)));
			result=mix(sky,textureLod(scene_color,uv,.55).rgb,edge*.87);break;
		}
		last_difference=diff;
	}
	return result;
}
float patch_value(ivec2 tile){
	uint h=uint(tile.x)*1664525u+uint(tile.y)*1013904223u;
	h^=h>>16u; h*=2246822519u; h^=h>>13u;
	return float(h & 65535u)/65535.;
}
float patches(vec2 uv){
	ivec2 tile=ivec2(floor(uv));vec2 f=fract(uv);f=f*f*(3.-2.*f);
	return mix(mix(patch_value(tile),patch_value(tile+ivec2(1,0)),f.x),
		mix(patch_value(tile+ivec2(0,1)),patch_value(tile+ivec2(1,1)),f.x),f.y);
}
#include "res://terrain/curvature.gdshaderinc"
vec2 offset_seed(ivec2 t){return vec2(patch_value(t),patch_value(t+ivec2(71,-63)));}
vec2 irregular(vec2 uv){
 vec2 grid=mat2(vec2(1.,0.),vec2(-.577,1.155))*uv*.94;
 ivec2 c=ivec2(floor(grid));vec2 f=fract(grid);
 ivec2 a=c;vec3 w=vec3(1.-f.x-f.y,f.x,f.y);
 if(w.x<0.){a+=ivec2(1);w=vec3(-w.x,1.-f.y,1.-f.x);}
 w=w*w;w/=length(w);vec2 x=dFdx(uv),y=dFdy(uv);
 return w.x*(textureGrad(normal_a,uv+offset_seed(a),x,y).rg*2.-1.)+w.y*(textureGrad(normal_a,uv+offset_seed(c+ivec2(1,0)),x,y).rg*2.-1.)+w.z*(textureGrad(normal_a,uv+offset_seed(c+ivec2(0,1)),x,y).rg*2.-1.);
}
void fragment(){
	float terrain_height=chart_height(pos.xz)-coastal_drop(CAMERA_POSITION_WORLD+chart_origin,pos.xz);
	// Test each fragment too. A coarse offshore grid triangle may span a headland.
	if(terrain_height>=max(.015,pos.y+.012)){discard;}
	// Sample the actual walking hull widths in the moving ship frame.
	if(!open_shallop && hull_length>0. && distance(pos.xz,vessel)<hull_length*.60){
		vec3 q=(shallop_from_world*vec4(pos-chart_origin,1.)).xyz;
		float station=(q.z/hull_length+.50)*24.;
		if(station>=0. && station<24.){
			int i=int(floor(station));
			float width=mix(hull_widths[i],hull_widths[i+1],fract(station));
			if(abs(q.x)<width && q.y>-.18*hull_length && q.y<.22*hull_length){discard;}
		}
	}
	// Keep crests outside the low open sole even when the hull is heeled and laden.
	if(open_shallop && distance(pos.xz,vessel)<4.5){
		vec3 q=(shallop_from_world*vec4(pos-chart_origin,1.)).xyz;
		float z=q.z/4.;
		if(abs(z)<.98){
			float k=-.53+.41*pow(abs(z),2.7);
			float sheer=.94+.34*pow(max(-z,0.),2.4)+.23*pow(max(z,0.),2.3);
			float height=clamp((q.y-k)/(sheer-k),0.,1.);
			float t=height;
			for(int step=0;step<3;step++){
				t=clamp(t-(.15*t+.85*pow(t,1.55)-height)/(.15+1.3175*pow(t,.55)),0.,1.);
			}
			float inner=(.009+1.291*pow(1.-z*z,.98)*(1.+.035*z))*pow(sin(t*1.570796),.87)-.07;
			if(q.y>k && q.y<sheer && abs(q.x)<inner){discard;}
		}
	}

	vec2 p=pos.xz;
	float distance_to_eye=length((CAMERA_POSITION_WORLD+chart_origin)-pos);
	// Use fixed world axes. Rotating world positions by the live wind spun
	// the surface about the chart origin when the wind veered in the channel.
	// Incommensurate rotated domains and a low-frequency distortion field.
	mat2 rot=mat2(vec2(.7986,.6018),vec2(-.6018,.7986));
	vec2 field=texture(flow_map,rot*p*.0137).rg-.5;
	vec2 warp=field*.56+(texture(flow_map,p*.037+clock*.0015).rg-.5)*.17;
	vec2 broad_uv=-p*vec2(.096,.14)+surface_drift_metres*vec2(.144,.21);
	vec2 detail_uv=(mat2(vec2(.263,.199),vec2(-.169,.224))*(p-surface_drift_metres));
	vec2 a=irregular(broad_uv+warp);
	vec2 b=transpose(rot)*(texture(normal_b,detail_uv-warp.yx*1.38).rg*2.-1.);
	vec3 state=sea_state(p);
	float dx=state.y;
	float dz=state.z;
	vec2 chop=(-a)*(.18+.18*weather)+b*.11;
	float local_rain=voyage_conditions(p).x;
	vec2 impacts=rain_slopes(p,local_rain*sky_exposure(p),distance_to_eye);
	float depth_factor=shoaling(terrain_height);
	vec3 n=normalize(vec3(-dx*depth_factor+chop.x+impacts.x,1.,-dz*depth_factor+chop.y+impacts.y));
	vec3 v=normalize((CAMERA_POSITION_WORLD+chart_origin)-pos);
	vec3 reflected=reflect(-v,n);reflected.y=abs(reflected.y);
	float horizon=smoothstep(.025,.48,reflected.y);
	vec3 sky=mix(vec3(.45,.59,.70),vec3(.13,.32,.58),horizon);
	sky=mix(sky,vec3(.25,.29,.32),weather)*mix(.025,.86,daylight);
	float sunset=(1.-smoothstep(.015,.18,abs(sun_height)))*daylight;
	sky+=vec3(.59,.21,.07)*sunset*pow(max(dot(reflected,sun_dir),0.),5.)*(1.-horizon);
	vec3 view_normal=normalize(mat3(VIEW_MATRIX)*n);
	if(reflect_harbor && distance_to_eye<120.){
		sky=harbor_reflection(VERTEX+view_normal*.055,reflect(normalize(VERTEX),view_normal),sky,PROJECTION_MATRIX,INV_PROJECTION_MATRIX);
	}
	float terrain_depth=max(.0,-terrain_height);
	float raw=textureLod(scene_depth,SCREEN_UV,0.).r;
	vec3 bottom=view_position(SCREEN_UV,raw,INV_PROJECTION_MATRIX);
	float travel=raw>.00001 ? max(0.,VERTEX.z-bottom.z) : 100.;
	vec2 refracted=clamp(SCREEN_UV+view_normal.xy*(.020+.010*weather)*smoothstep(.0,2.,travel)/max(1.,-VERTEX.z*.13),vec2(.001),vec2(.999));
	float d2=textureLod(scene_depth,refracted,0.).r;
	vec3 bent=view_position(refracted,d2,INV_PROJECTION_MATRIX);
	if(d2<.00001 || bent.z>VERTEX.z-.035){refracted=SCREEN_UV;bent=bottom;}
	float water_path=clamp(length(bent-VERTEX),.0,100.);
	vec3 bottom_world=(INV_VIEW_MATRIX*vec4(bent,1.)).xyz+chart_origin;
	float frame=mod(clock*9.,16.);
	float caustic=mix(texture(caustics,vec3(bottom_world.xz*.31,floor(frame))).r,texture(caustics,vec3(bottom_world.xz*.31,mod(floor(frame)+1.,16.))).r,fract(frame));
	vec3 seafloor=textureLod(scene_color,refracted,.0).rgb*(.81+caustic*.60*(1.-weather)*exp(-water_path*.15)*daylight);
	vec3 transmission=exp(-vec3(.48,.155,.105)*water_path);
	float shelf=exp(-terrain_depth*.13);
	vec3 body=mix(vec3(.006,.041,.075),vec3(.016,.154,.134),shelf);
	body=mix(body,vec3(.018,.048,.054),weather*.72)*mix(.08,1.,daylight);
	vec3 through=seafloor*transmission+body*(1.-transmission);
	float fresnel=.022+.978*pow(1.-clamp(dot(n,v),0.,1.),5.);
	// Reflections from the overexposed HDR shoreline taper into the scene's horizon haze.
	vec3 water=mix(through,sky,fresnel);
	vec3 h=normalize(v+sun_dir);
	float glint=pow(max(0.,dot(n,h)),mix(420.,125.,weather))*smoothstep(-.025,.12,sun_height);
	water+=vec3(1.,.81,.56)*glint*2.6*(1.-weather*.88);
	// Each moving wave facet reflects the Moon only when its normal bisects the
	// viewer and the lunar direction. The broader lobe models unresolved ripples.
	if(moon_light.w>0.000001 && dot(n,moon_light.xyz)>0.){
		vec3 lunar_half=normalize(v+moon_light.xyz);
		float alignment=max(dot(n,lunar_half),0.);
		float roughness=clamp(weather+.23*dot(wind_chop,vec4(1.)),0.,1.);
		float core=pow(alignment,mix(720.,250.,roughness));
		float skirt=pow(alignment,mix(92.,48.,roughness));
		float silver=(core*31.+skirt*2.5)*moon_light.w;
		water+=vec3(.72,.83,1.)*silver;
	}
	// Each end of the nearest berth casts its own glint beyond the edge of the boards.
	if (berth_lit) {
		for (int i = 0; i < 2; i++) {
			vec3 wick_world=berth_wicks[i].xyz;
			float wick_energy=berth_wicks[i].w;
			vec3 to_lamp = wick_world - pos;
			float d2_lamp = dot(to_lamp,to_lamp);
			if (wick_energy > 0.0 && d2_lamp < 49.0) {
				vec3 lamp_ray = normalize(to_lamp);
				float t_deck = clamp((1.4425 - pos.y) / max(to_lamp.y,0.01), 0.0, 1.0);
				vec2 crossing = mix(pos.xz, wick_world.xz,t_deck) - pier_corners[i];
				float clear = smoothstep(-0.04,0.06,max(dot(crossing,pier_outward),dot(crossing,i==0?pier_end:-pier_end)));
				float nv = max(dot(n,v),0.001);
				float nl = max(dot(n,lamp_ray),0.0);
				vec3 half_lamp = normalize(v + lamp_ray);
				float nh = max(dot(n,half_lamp),0.0);
				float vh = max(dot(v,half_lamp),0.0);
				float a2 = 0.017;
				float den = nh * nh * (a2 - 1.0) + 1.0;
				float distribution = a2 / (PI * den * den);
				float fresnel_lamp = 0.021 + 0.979 * pow(1.0 - vh,5.0);
				float visibility = 0.5/max(0.04, nl*sqrt(a2+(1.0-a2)*nv*nv)+nv*sqrt(a2+(1.0-a2)*nl*nl));
				float falloff = (1.0-smoothstep(25.0,49.0,d2_lamp)) / max(d2_lamp,0.16);
				water += vec3(1.0,0.46,0.18) * (wick_energy * 5.0 * clear * falloff * distribution * fresnel_lamp * visibility * nl);
			}
		}
	}
	vec2 offset=p-vessel;
	float trail=dot(offset,aft), beam=abs(dot(offset,vec2(-aft.y,aft.x)));
	float wake=(1.-smoothstep(.06,.70,abs(beam-1.4-max(trail,0.)*.14)))*smoothstep(-4.,1.,trail)*(1.-smoothstep(7.,43.,trail))*clamp(way*.22,0.,1.);
	float filaments=texture(foam_map,(p-surface_drift_metres)*.31+warp).r;
	float shore=0.;
	if(terrain_depth<4.){
		float phase=clock*.87+terrain_height*2.2+.7*sin(p.x*.016+p.y*.021);
		float lip=smoothstep(.48,.92,sin(phase));
		float lace=smoothstep(-.8,.1,sin(phase-.9))*(1.-lip);
		shore=(lip*.79+lace*.37)*(1.-smoothstep(.05,2.8,terrain_depth))*shelter(p);
	}
	float energy=dot(wind_chop,vec4(1.));
	// Breaking occurs in local packets where a crest has a steep face.
	// Evaluate at the fragment, independently of the camera-following mesh.
	vec2 drifted=rot*(p-surface_drift_metres);
	float packet=patches(drifted*vec2(1.76,.63)+warp)*.72+patches(drifted.yx*2.31+warp)*.28;
	float height=state.x*depth_factor/(.65+.5*energy);
	float slope=length(state.yz)*depth_factor;
	float group=patches(drifted*.19+warp);
	float crests=smoothstep(.51,.83,group+.16*height)*smoothstep(.012,.056,slope+.035*length(a))
		*smoothstep(.61,.82,packet)*smoothstep(.15,1.5,energy)*.83;
	crests*=1.-smoothstep(.35,2.8,length(fwidth(p)));
	float white=clamp((wake+shore+crests)*smoothstep(.27,.76,filaments),0.,.88);
	water=mix(water,vec3(.67,.77,.73)*mix(.08,1.,daylight),white);
	vec3 strike=normalize(flash_source-pos);
	float lightning=pow(max(dot(reflect(-strike,n),v),0.),35.)*flash_power;
	water+=vec3(.69,.83,1.)*lightning;
	float haze=(1.-exp(-distance_to_eye*mix(.00012,.00085,weather)))*.92;
	vec3 result=mix(water,vec3(.40,.53,.61)*mix(.10,1.,daylight),haze);
	ALBEDO=OUTPUT_IS_SRGB ? pow(max(result,vec3(0.)),vec3(.4545)) : result;
	ALPHA=1.;
}
