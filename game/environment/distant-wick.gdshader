shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
instance uniform float brightness = 1.;
instance uniform float visibility_metres = 60000.;
varying float distance_to_eye;

void vertex(){
	vec3 center=(MODELVIEW_MATRIX*vec4(0.,0.,0.,1.)).xyz;
	distance_to_eye=length(center);
	// Keep a distant flame visible across a few samples, without lighting the surrounding sea.
	float width=max(.072,(-center.z)*18.0/(VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1])));
	POSITION=PROJECTION_MATRIX*vec4(center-normalize(center)*mix(.28,4.,smoothstep(50.,250.,distance_to_eye))+vec3(VERTEX.xy*width,0.),1.);
}
void fragment(){
	float r=length(UV-.5)*2.;
	ALBEDO=mix(vec3(.97,.42,.13),vec3(1.,.85,.55),1.-smoothstep(.05,.55,r));
	ALPHA=(.8*(1.-smoothstep(.17,.61,r))+.2*(1.-smoothstep(.1,1.,r)))*smoothstep(3.,15.,distance_to_eye)*(1.-smoothstep(2100.,2500.,distance_to_eye))*brightness*exp(-3.912*distance_to_eye/max(visibility_metres,15.));
}
