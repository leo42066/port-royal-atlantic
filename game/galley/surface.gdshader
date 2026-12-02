shader_type spatial;
uniform vec4 base : source_color;
uniform float metal=0.0;
uniform float coal=0.0;
uniform float glow=0.8;
varying vec3 p;
float hash(vec3 v){return fract(sin(dot(v,vec3(97.7,119.3,127.1)))*43758.55);}
float noise3(vec3 v){
 vec3 i=floor(v), f=fract(v);f=f*f*(3.0-2.0*f);
 return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),
 mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);
}
void vertex(){p=VERTEX;}
void fragment(){
 float wear=noise3(p*55.0),scale=noise3(p*175.0),patina=smoothstep(0.61,0.89,wear)*metal;
 ALBEDO=mix(base.rgb*(0.69+0.64*wear+0.24*scale),vec3(.12,.052,.025),patina*.7);
 ROUGHNESS=.66+.29*scale; METALLIC=metal*(.62-.42*patina);
 if(coal>0.0){
  float hot=(1.0-smoothstep(.06,.15,abs(wear-.48)))*(.4+.6*scale)*coal;
  ALBEDO=mix(ALBEDO,vec3(.17,.13,.11),smoothstep(.64,.92,wear));
  EMISSION=hot*vec3(1.5,.21,.025)*glow;
 }
}
