shader_type spatial;
render_mode cull_disabled;
uniform mat4 body;
uniform mat4 part;
uniform vec4 tint:source_color=vec4(.24,.27,.31,1.);
uniform sampler2D markings:source_color,hint_default_white;
uniform float beat=0.;
uniform float arch=0.;
vec3 curve(vec3 p){
 float tail=smoothstep(-2.5,6.7,p.z);
 float stroke=sin(beat-p.z*.47);
 p.y+=tail*tail*(1.15*stroke+.84*arch)+arch*.46*(1.-smoothstep(0.,5.,abs(p.z)));
 p.x+=.12*tail*sin(.54*beat-p.z*.37);
 p.y-=smoothstep(1.4,3.5,abs(p.x))*(1.-smoothstep(2.,4.,p.z))*(.18+.27*sin(beat*.61+p.x));
 return p;
}
void vertex(){
 vec3 p=(body*vec4(VERTEX,1.)).xyz;
 vec3 q=curve(p);
 vec3 dz=(curve(p+vec3(0.,0.,.05))-q)*20.;
 vec3 n=transpose(mat3(part))*NORMAL;
 n.z-=dot(n.xy,dz.xy);
 NORMAL=normalize(transpose(mat3(body))*n);
 VERTEX=(part*vec4(q,1.)).xyz;
}
void fragment(){ALBEDO=tint.rgb*texture(markings,UV).rgb;ROUGHNESS=.41;}
