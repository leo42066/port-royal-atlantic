shader_type spatial;
render_mode cull_disabled;
uniform int region=0;
uniform float beat=0.;
uniform float fold=0.;
uniform float flex=0.;
varying vec3 rest;
varying vec3 rest_n;
float hash(vec3 p) {p=fract(p*.1031);p+=dot(p,p.yzx+33.33);return fract((p.x+p.y)*p.z);}
float flecks(vec3 p){
 vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),
 mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1)),f.x),f.y),f.z);
}
vec3 bend(vec3 p){
 float stroke=sin(beat-p.z*.39);
 if(region==2)p.y+=(abs(p.x)-1.)*.26*sin(beat*.58+p.x*.15);
 // Progressive flex through the tail stock, then independent wrist rotation.
 float ang=(.21*stroke*(1.-fold*.8)+flex)*smoothstep(1.,6.,p.z);
 float hinge=(.21*sin(beat-2.95)+.45*fold)*smoothstep(5.8,6.6,p.z);
 float limb=max(0.,p.z-5.85);
 p.y+=limb*sin(hinge);
 p.z-=limb*(1.-cos(hinge));
 vec2 arm=p.yz-vec2(0,1);
 p.yz=vec2(arm.x*cos(ang)+arm.y*sin(ang),-arm.x*sin(ang)+arm.y*cos(ang))+vec2(0,1);
 p.y+=fold*.32*exp(-.15*p.z*p.z);
 return p;
}
void vertex(){
 rest=VERTEX;rest_n=NORMAL;
 vec3 q=bend(rest);
 mat3 deriv=mat3((bend(rest+vec3(.01,0,0))-q)*100.,(bend(rest+vec3(0,.01,0))-q)*100.,(bend(rest+vec3(0,0,.01))-q)*100.);
 NORMAL=normalize(transpose(inverse(deriv))*NORMAL);
 VERTEX=q;
}
void fragment(){
 float coarse=flecks(rest*2.8);
 float salt=flecks(rest*18.);
 float skin=.68*coarse+.32*salt;
 vec3 back=mix(vec3(.016,.023,.030),vec3(.076,.087,.092),skin);
 float pale=smoothstep(.50,.73,-rest_n.y+(.5-skin)*.48);
 if(region==1){
  // Jagged white fields on the underside, black trailing edge and central notch.
  pale*=smoothstep(.17,.46,abs(rest.x)+.32*(coarse-.5))*(1.-smoothstep(7.2,7.62,rest.z+.36*coarse-.12*abs(rest.x)));
 }else if(region==2){
  pale=max(pale,smoothstep(1.65,2.5,abs(rest.x)+.8*coarse));
 }else pale*=1.-smoothstep(-.2,2.6,rest.z);
 vec3 col=mix(back,vec3(.32,.35,.33)*(.53+.63*skin),pale);
 if(region==0){
  float grooves=pow(.5+.5*cos(atan(rest_n.x,-rest_n.y)*63.),10.);
  col*=1.-.42*grooves*pale;
  float lip=-.055-.34*smoothstep(-5.8,-3.55,rest.z);
  float mouth=(1.-smoothstep(.012,.049,abs(rest.y-lip)))*(1.-smoothstep(-3.9,-3.29,rest.z));
  float eye=1.-smoothstep(.059,.091,length((rest.yz-vec2(-.24,-3.34))*vec2(1.18,.9)));
  float blow=(1.-smoothstep(.035,.077,length(vec2(abs(rest.x)-.114,(rest.z+3.03)*.34))))*step(.7,rest.y);
  col*=1.-.94*max(blow,max(mouth,eye));
  col+=.14*smoothstep(.77,.89,salt)*smoothstep(.57,.67,coarse)*(1.-smoothstep(-4.8,-3.6,rest.z));
 }
 ALBEDO=OUTPUT_IS_SRGB?pow(col,vec3(.4545)):col;
 ROUGHNESS=.30+skin*.18;SPECULAR=.54;
}
