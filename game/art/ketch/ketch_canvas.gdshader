shader_type spatial;
render_mode cull_disabled;
uniform sampler2D linen : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec4 dye : source_color=vec4(1.);
uniform bool cloth=true;
uniform int cut=0;
uniform float hoist=1.;
uniform float pressure=.8;
uniform float luff=.0;
uniform float clock=.0;

vec3 cloth_shape(vec2 uv, float set, float wind, float flutter) {
	float u=uv.x; float v=uv.y; float s=2.*u-1.;
	float su=sin(PI*u); float sv=sin(PI*v);
	if(cut==2){
		vec3 tack=vec3(-.046,.02,-1.25);
		vec3 clew=vec3(-.046,.56,3.46);
		vec3 peak=vec3(-.046,5.08,2.79);
		vec3 foot=mix(tack,clew,u*mix(.055,1.,set));
		vec3 p=mix(foot,peak+vec3(0.,-.014,.022)*u,v);
		p.y+=.105*su*(1.-v)*set;
		p.x+=(-.19+wind*.39)*su*sv*set+.042*(1.-set)*sin(37.*u)*sv;
		p.x+=flutter*.036*u*sv*sin(clock*5.7+v*17.-u*4.);
		return p;
	}
	float span=mix(cut==0?5.02:3.66,cut==0?4.51:2.97,v);
	float head=-.108-.072*s*s;
	float low=-(cut==0?5.76:3.38)+.352*(1.-s*s);
	float drop=mix(.042,1.,set);
	float y=mix(head,mix(low,head,v),drop);
	float fold=(1.-set)*.077*sin(v*37.+u*4.)*sin(PI*v);
	float z=(.34*(1.-v)-.54*sv*(.42+.58*(1.-s*s)))*drop-.066;
	z+=-wind*(cut==0?.94:.63)*sv*(.23+.77*su)*set+fold;
	z+=flutter*.060*(1.-v)*sin(clock*6.1+u*21.);
	return vec3(s*mix(cut==0?4.51:2.97,span,drop),y,z);
}
void vertex(){
	vec2 st=clamp(UV2,vec2(0.),vec2(1.));
	VERTEX+=cloth_shape(st,hoist,pressure,luff)-cloth_shape(st,1.,0.,0.);
	if(cloth){
		vec3 du=cloth_shape(st+vec2(.002,0),hoist,pressure,luff)-cloth_shape(st-vec2(.002,0),hoist,pressure,luff);
		vec3 dv=cloth_shape(st+vec2(0,.002),hoist,pressure,luff)-cloth_shape(st-vec2(0,.002),hoist,pressure,luff);
		NORMAL=-normalize(cross(du,dv));
	}
}
void fragment(){
	vec3 tex=texture(linen,UV).rgb*dye.rgb;
	ALBEDO=tex;ROUGHNESS=cloth?.95:.83;
	if(cloth){BACKLIGHT=tex*.26;}
	if(!FRONT_FACING){NORMAL=-NORMAL;}
}
