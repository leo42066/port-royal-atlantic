shader_type spatial;
render_mode cull_disabled;
global uniform vec3 chart_origin;
uniform sampler2D baked : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D timber : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D masonry : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tiles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plaster : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D masonry_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tiles_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plaster_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 box_min;
uniform vec3 box_max;
uniform bool receiving=false;
uniform bool fitted = false;
global uniform float harbor_dusk;
varying flat float household;
varying vec3 local_pos;
varying vec3 facade_tint;
uniform bool port_royal_shell=false;
varying vec3 local_normal;
void vertex(){
	local_pos=VERTEX;
	household=fract(sin(dot(mod(MODEL_MATRIX[3].xz+chart_origin.xz,vec2(593.0)),vec2(.347,.729)))*1487.0);
	facade_tint=COLOR.rgb;
	local_normal=NORMAL;
}
void fragment(){
	vec3 paint=texture(baked,UV).rgb;
	vec3 an=abs(normalize(local_normal));
	bool roof=local_pos.y>box_max.y*.49 && an.y>.23 && an.y<.96;
	vec2 surface=an.y>.70 ? local_pos.xz : (an.x>an.z ? vec2(local_pos.z,-local_pos.y) : vec2(local_pos.x,-local_pos.y));
	vec2 tile=surface*.40;
	vec3 detail, relief;
	float luma=dot(paint,vec3(.2126,.7152,.0722));
	bool doors=receiving && abs(local_pos.x)<1.46 && local_pos.z> -1.53 && local_pos.z<.18 && local_pos.y<2.64 && local_pos.y>.07 && an.y<.94;
	bool pane=!doors && an.y<.18 && paint.b>paint.r*1.04 && luma<.16;
	if(roof){
		tile=vec2((an.x>an.z ? local_pos.z : local_pos.x)*.44,-local_pos.y*.75);
		detail=texture(tiles,tile).rgb;
		relief=texture(tiles_n,tile).xyz;
	}else if(doors || (paint.r>paint.b*1.48 && luma<.205)){
		tile=surface*vec2(.37,.48);
		detail=texture(timber,tile).rgb;
		relief=texture(timber_n,tile).xyz;
	}else if(paint.r>paint.g*1.23 && !pane){
		detail=texture(masonry,tile).rgb;
		relief=texture(masonry_n,tile).xyz;
	}else{
		tile=surface*.67;
		detail=texture(plaster,tile).rgb;
		relief=texture(plaster_n,tile).xyz;
	}
	vec3 N=normalize(NORMAL);
	vec3 dp1=dFdx(VERTEX),dp2=dFdy(VERTEX);
	vec3 q1=cross(dp2,N),q2=cross(N,dp1);
	vec2 t1=dFdx(tile),t2=dFdy(tile);
	vec3 tangent=q1*t1.x+q2*t2.x,bitangent=q1*t1.y+q2*t2.y;
	float scale=inversesqrt(max(1.e-14,max(dot(tangent,tangent),dot(bitangent,bitangent))));
	vec2 bump=(relief.rg*2.-1.)*(pane ? .02 : .72);
	NORMAL=normalize(N+(tangent*bump.x+bitangent*bump.y)*scale);
	float lightness=dot(detail,vec3(.2126,.7152,.0722));
	float grain=clamp(.65+lightness*2.20,.62,1.48);
	float floor_edge=smoothstep(.12,1.55,local_pos.y+.10*sin(local_pos.x*2.+local_pos.z));
	float edge=min(local_pos.x-box_min.x,box_max.x-local_pos.x);
	float room=fitted ? smoothstep(.10,1.0,edge)*smoothstep(0.,1.2,-local_pos.z)*smoothstep(.06,1.2,local_pos.z-box_min.z)*(1.-smoothstep(3.6,4.9,local_pos.y)) : 0.;
	ALBEDO=paint*(fitted ? vec3(1.) : mix(vec3(1.),facade_tint,.54))*grain*mix(.70,1.,floor_edge)*mix(1.,.65,room);
	if(doors){
		float woodtone=texture(timber,surface*vec2(.60,.18)).r;
		ALBEDO=mix(vec3(.29,.172,.091),vec3(.59,.395,.217),woodtone);
	}
	if(port_royal_shell && !pane && !roof){
		float plaster_mask=smoothstep(.20,.48,luma)*(1.-smoothstep(.78,.96,luma));
		ALBEDO*=mix(vec3(1.),facade_tint*1.15,plaster_mask*.78);
	}
	if(pane && !roof && household>.61 && local_pos.y>0.65){
		float upper=step(3.95,local_pos.y);
		float occupied=step(.36,fract(household*13.4+upper*.62+step(0.0,local_normal.z)*.39));
		EMISSION=vec3(.32,.132,.043)*occupied*harbor_dusk*(.42+household*.55);
	}
	ROUGHNESS=pane ? .23 : (roof ? .74 : .85);
	SPECULAR=pane ? .48 : .28;
}
