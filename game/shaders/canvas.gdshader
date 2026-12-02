shader_type spatial;
render_mode cull_disabled;
uniform float clock;
uniform float side=1.;
uniform bool square_rig=false;
uniform sampler2D canvas_map: source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float luff;
void vertex(){
	float panel=sin(UV.x*3.14159)*sin(UV.y*3.14159);
	float flutter=sin(UV.y*19.-clock*8.+UV.x*5.)*UV.x*.07;
	if(square_rig){VERTEX.z+=side*(panel*.79+flutter*luff);}
	else{VERTEX.x+=side*(panel*.45+flutter*luff);}
	NORMAL=normalize(vec3(1.,-.13*cos(UV.y*3.14159)*sin(UV.x*3.14159),-.26*cos(UV.x*3.14159)*sin(UV.y*3.14159)));
 if(square_rig){NORMAL=NORMAL.zyx;}
}
void fragment(){
	vec3 base=texture(canvas_map,UV*vec2(1.25,1.5)).rgb;
	float x=UV.x*10.;
	float seam_dist=abs(fract(x+.5)-.5);
	float aa=max(fwidth(x),.002);
	float lap=1.-smoothstep(.014-aa,.035+aa,seam_dist);
	float hem_dist=min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y));
	float hem=1.-smoothstep(.010,.022,hem_dist);
	float diagonal=(1.-smoothstep(.015,.028,abs((UV.y-.02)-UV.x*.38)))*(1.-smoothstep(.02,.30,UV.x));
	float strip=floor(x+.008);
	float linen=.97+.030*sin(17.7*strip);
	ALBEDO=base*vec3(1.,.97,.89)*linen*(1.-.14*lap-.17*hem-.075*diagonal);
	ROUGHNESS=.94;
	BACKLIGHT=base*vec3(.31,.24,.15)*(1.-.62*max(lap,hem));
	if(!FRONT_FACING){NORMAL=-NORMAL;}
}
