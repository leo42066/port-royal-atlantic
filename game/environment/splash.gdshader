shader_type spatial;
render_mode blend_mix,unshaded,depth_draw_never,cull_disabled;
uniform float age=0.;
uniform float height=1.;
float h(vec2 v){return fract(538.12*sin(dot(v,vec2(21.2,47.8))));}
float noise2(vec2 p){
 vec2 i=floor(p), f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+1.),f.x),f.y);
}
void vertex(){
 vec3 pos=MODEL_MATRIX[3].xyz+INV_VIEW_MATRIX[0].xyz*VERTEX.x*(2.+height)*(1.+age)*1.6;
 pos.y+=(VERTEX.y+.5)*height*(.06+.94*sin(3.14159*clamp(pow(age,.59),0.,1.)));
 POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(pos,1.);
}
void fragment(){
 float x=2.*UV.x-1.;
 float y=1.-UV.y;
 vec2 q=vec2(UV.x*23.,UV.y*6.+age*3.);
 float n=.52*noise2(q)+.31*noise2(q*2.6)+.17*noise2(q*7.);
 float density=(1.-x*x)*(.47+.62*n)-y;
 ALBEDO=vec3(.85,.91,.93);
 ALPHA=smoothstep(-.06,.16,density)*(.27+.60*n)*(1.-smoothstep(.36,1.,age))*smoothstep(.0,.07,1.-abs(x));
}
