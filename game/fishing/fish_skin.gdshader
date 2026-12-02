shader_type spatial;
render_mode cull_disabled;
uniform vec4 back_color : source_color;
uniform vec4 side_color : source_color;
uniform int pattern = 0;
uniform float doneness=0.;
uniform float swim = 0.;
void vertex(){
	float tail = smoothstep(0.05,0.52,-VERTEX.x);
	VERTEX.z += sin(swim-VERTEX.x*6.)*tail*tail*.105;
	NORMAL.z += cos(swim-VERTEX.x*6.)*tail*.16;
}
void fragment(){
	float dorsal=clamp(UV.y,0.,1.);
	vec3 flank=mix(side_color.rgb*1.10,side_color.rgb,dorsal);
	flank=mix(flank,back_color.rgb,smoothstep(.38,.97,dorsal));
	float band=0.;
	if(pattern==1){band=smoothstep(.54,.90,sin(UV.x*99.+sin(dorsal*15.)*2.))*smoothstep(.49,.82,dorsal)*.58;}
	if(pattern==2){flank+=vec3(.11,.074,-.022)*smoothstep(.78,1.,sin(dorsal*56.+UV.x*2.));}
	if(pattern==3){band=smoothstep(.72,.96,dorsal)*.26+smoothstep(.88,1.,sin(UV.x*110.)*sin(dorsal*26.))*.57;}
	if(pattern==4){band=smoothstep(.76,1.,sin(UV.x*34.+dorsal))*smoothstep(.25,.78,dorsal)*.29;}
	flank*=1.-band;
	float scales=sin(UV.x*365.+floor(dorsal*50.)*3.14)*sin(dorsal*302.);
	float detail=1.-smoothstep(.1,.92,fwidth(UV.x)*365.);
	ALBEDO=flank*(1.+scales*.085*detail);
	ALBEDO=mix(ALBEDO,mix(vec3(.36,.178,.058),vec3(.092,.042,.014),pow(.5+.5*cos(UV.x*53.),8.)),doneness*.94);
	ROUGHNESS=.34+.37*doneness+scales*.065*detail; METALLIC=.17; SPECULAR=.68;
}
