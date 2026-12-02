shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform float age=1.;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*438.5453);}
float noise2(vec2 p){
	vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex(){
	vec3 right=INV_VIEW_MATRIX[0].xyz;
	vec3 up=INV_VIEW_MATRIX[1].xyz;
	vec3 orig=MODEL_MATRIX[3].xyz;
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(orig+right*VERTEX.x*(.48+age*2.3)+up*(VERTEX.y+.5)*(.35+2.1*age),1.);
}
void fragment(){
	vec2 q=vec2((UV.x-.5)/(.12+.26*(1.-UV.y)),(UV.y-.52)*2.);
	float grain=noise2(UV*8.+vec2(age,-age*2.));
	float density=(1.-smoothstep(.35,1.,length(q)+.38*(grain-.5)))*(.26+.74*grain);
	ALBEDO=vec3(.77,.82,.83);
	ALPHA=density*.47*smoothstep(0.,.12,age)*(1.-smoothstep(.42,1.,age));
}
