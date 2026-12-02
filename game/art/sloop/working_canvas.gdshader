shader_type spatial;
render_mode cull_disabled;
uniform sampler2D textile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 dye : source_color=vec4(1.);
uniform bool cloth=true;
uniform bool jib=false;
uniform float hoist=1.;
uniform float pressure=0.7;
uniform float luff=0.;
uniform float clock=0.;
varying float thickness;
void vertex(){
	vec2 st=clamp(UV2,vec2(0.),vec2(1.));
	float u=st.x, v=st.y;
	float lift=mix(.022,1.,hoist);
	float angle=mix(.07,.476,hoist);
	if(jib){
		VERTEX.y-=(1.-lift)*v*7.32;
		VERTEX.z-=(1.-lift)*v*5.64;
	}else{
		float peak_height=.12+5.58*hoist+2.86*sin(angle)*u;
		float peak_z=.085+2.86*cos(angle)*u;
		VERTEX.y+=v*(peak_height-mix(5.703,7.002,u));
		VERTEX.z+=v*(peak_z-mix(.085,2.55,u));
	}
	float span=sin(3.141593*u);
	float rise=sin(3.141593*v);
	float draft=(jib?.55:.70)*pressure*hoist;
	float belly=span*rise*(1.21-.46*u);
	float loose=sin(clock*6.2+v*21.-u*8.)*.036*luff*hoist*u*rise;
	float folds=.045*(1.-hoist)*sin(v*44.+u*1.7)*span;
	VERTEX.x+=draft*belly+loose+folds;
	float du=3.141593*cos(3.141593*u)*rise*(1.21-.46*u)-.46*span*rise;
	float dv=span*3.141593*cos(3.141593*v)*(1.21-.46*u);
	float breadth=jib?max(.38,4.92*(1.-v)):mix(5.38,2.47,v);
	float dz=draft*du/breadth;
	float dy=(draft*dv-dz*(jib?5.6:-2.77*u))/max(.15,(jib?7.3:5.9)*lift);
	if(cloth){NORMAL=normalize(vec3(1.,-dy,-dz));}
	else{NORMAL=normalize(NORMAL+vec3(0.,-dy,-dz)*NORMAL.x);}
	thickness=smoothstep(.015,.06,min(min(u,1.-u),min(v,1.-v)));
}
void fragment(){
	vec3 c=texture(textile,UV).rgb*dye.rgb;
	ALBEDO=c;
	ROUGHNESS=cloth?.91:.81;
	if(cloth){BACKLIGHT=c*mix(.13,.30,thickness);}
	if(!FRONT_FACING){NORMAL=-NORMAL;}
}
