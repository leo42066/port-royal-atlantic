shader_type spatial;
render_mode cull_disabled;
uniform float paid_length = 0.;
uniform vec3 down_local = vec3(0.);
void vertex(){
	if(paid_length>0.){
		float u=VERTEX.y;
		VERTEX.y=u*paid_length;
		VERTEX+=down_local*4.*u*(1.-u);
		UV.y*=paid_length;
	}
}
void fragment(){
	float phase=UV.x*3.+UV.y*39.;
	float fade=1.-smoothstep(.12,.52,fwidth(phase));
	float twist=cos(6.283185*phase)*fade;
	float fibre=sin(6.283185*(UV.x*24.-UV.y*78.))*(1.-smoothstep(.05,.4,fwidth(UV.y*78.)));
	ALBEDO=mix(vec3(.18,.10,.045),vec3(.47,.32,.17),.60+.22*twist+.065*fibre);
	ROUGHNESS=.89;
}
