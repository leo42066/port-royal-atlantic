shader_type spatial;
render_mode cull_disabled;
uniform sampler2D weave : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 dye : source_color = vec4(1.);
uniform bool cloth=true;
uniform bool staysail=false;
uniform float hoist=1.;
uniform float pressure=.75;
uniform float sheet_side=0.;
uniform float flutter=0.;
uniform float clock=0.;

vec3 shape(vec2 uv,float set_amount,float load,float side_pull) {
	float u=uv.x,v=uv.y;
	float su=sin(3.141593*u),sv=sin(3.141593*v);
	vec3 foot,head;
	float spread=mix(.046,1.,set_amount);
	if(staysail){
		vec3 tack=vec3(0.,1.325,-3.867);
		vec3 peak=mix(tack,vec3(0.,5.991,-1.086),mix(.024,1.,set_amount));
		foot=mix(tack,vec3(side_pull,1.687,-1.410),u);
		head=mix(peak,peak+vec3(0.,-.020,.025),u);
	}else{
		float angle=mix(.048,.440,set_amount);
		vec3 tack=vec3(0.,1.42,.032);
		vec3 clew=vec3(0.,1.60+1.09*(1.-set_amount),mix(.16,4.04,set_amount));
		vec3 peak=vec3(0.,1.30+5.28*cos(angle),.117+5.28*sin(angle));
		foot=mix(tack,clew,u);head=mix(vec3(0.,5.69,.038),peak,u);
	}
	vec3 p=mix(foot,head,v);
	p.y+=(staysail?.075:.105)*su*(1.-v)*spread;
	p.z-=(staysail?.052:.084)*sv*u*spread;
	p.x+=(staysail?.34:.53)*load*su*sv*(1.19-.4*u)*set_amount;
	return p;
}
void vertex(){
	vec2 st=clamp(UV2,vec2(0.),vec2(1.));
	vec3 rest=shape(st,1.,0.,0.);
	vec3 cut=shape(st,hoist,pressure,sheet_side);
	float su=sin(st.x*3.141593),sv=sin(st.y*3.141593);
	cut.x+=.035*flutter*hoist*st.x*sv*sin(19.*st.y+clock*6.1-7.*st.x)+.034*(1.-hoist)*sin(st.x*47.+st.y*2.3)*sv;
	VERTEX+=cut-rest;
	if(cloth){
		vec3 du=shape(st+vec2(.002,0.),hoist,pressure,sheet_side)-shape(st-vec2(.002,0.),hoist,pressure,sheet_side);
		vec3 dv=shape(st+vec2(0.,.002),hoist,pressure,sheet_side)-shape(st-vec2(0.,.002),hoist,pressure,sheet_side);
		NORMAL=normalize(cross(dv,du));
	}
}
void fragment(){
	vec3 c=texture(weave,UV).rgb*dye.rgb;
	ALBEDO=c;ROUGHNESS=cloth?.93:.82;
	if(cloth){BACKLIGHT=c*.30;}
	if(!FRONT_FACING){NORMAL=-NORMAL;}
}
