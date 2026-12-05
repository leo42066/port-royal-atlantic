shader_type spatial;
render_mode cull_disabled;
uniform sampler2D ripples:repeat_enable,filter_linear_mipmap;
uniform sampler2D foam:repeat_enable,filter_linear_mipmap;
uniform float churn;
global uniform vec3 chart_origin;
varying vec3 pos;
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz+chart_origin;}
void fragment(){
 vec2 p=pos.xz;
 vec2 a=texture(ripples,p*.061+TIME*vec2(.011,.008)).rg*2.-1.;
 vec2 b=texture(ripples,p.yx*.147+TIME*vec2(-.014,.009)).gr*2.-1.;
 vec2 slope=a*.51+b*.22;
 vec3 n=normalize(vec3(slope.x,1.,slope.y));NORMAL=(VIEW_MATRIX*vec4(n,0.)).xyz;
 float f=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
 float froth=texture(foam,p*.25+TIME*.03+slope).r;
 vec3 col=mix(vec3(.041,.17,.15),vec3(.22,.37,.39),f*.6);
 ALBEDO=mix(col,vec3(.76,.8,.74),churn*pow(froth,1.6)*(.35+.28*sin(p.y*.34+TIME)));
 ROUGHNESS=.24;METALLIC=.18;SPECULAR=.58;
}
