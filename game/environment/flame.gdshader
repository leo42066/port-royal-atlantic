shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float flutter=0.;
uniform float phase=0.;
uniform float pulse=0.;
void vertex(){
	float h=UV.y;
	float t=flutter+phase;
	float draft=sin(3.2*t-3.*h+sin(1.43*t))*.7+sin(9.6*t-4.2*h)*.3;
	float stream=sin(15.3*t-7.*h+sin(2.*t));
	VERTEX.xz*=1.0+0.13*stream*h+.08*pulse;
	VERTEX.x+=h*h*(.018*draft+.003*stream);
	VERTEX.z+=h*h*.008*sin(6.2*t-2.*h);
	VERTEX.y+=h*(.015*pulse+.003*stream);
}
void fragment(){
	float h=UV.y;
	float facing=abs(dot(normalize(NORMAL),VIEW));
	float heart=smoothstep(.14,.92,facing)*(1.-smoothstep(.47,.95,h));
	vec3 orange=vec3(1.,.23,.018);
	vec3 hot=vec3(1.,.89,.52);
	vec3 c=mix(orange,hot,heart);
	c=mix(vec3(.13,.22,.84),c,smoothstep(.015,.17,h));
	ALBEDO=OUTPUT_IS_SRGB ? pow(c,vec3(.4545)) : c*(1.05+1.25*heart);
	ALPHA=(.16+.80*smoothstep(.0,.6,facing))*smoothstep(0.,.07,h)*(1.-smoothstep(.84,1.,h));
}
