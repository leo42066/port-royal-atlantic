shader_type spatial;
render_mode cull_disabled,shadows_disabled;
uniform sampler2D letters:repeat_disable,filter_linear_mipmap;
uniform mat4 frame;
uniform vec4 panel;
uniform float side=0.;
varying vec3 pos;
varying float facing;
void vertex(){pos=(frame*vec4(VERTEX,1.)).xyz;facing=normalize((frame*vec4(NORMAL,0.)).xyz).z;}
void fragment(){
 vec2 uv=vec2(.5+(pos.x-side)/panel.x,.5-(pos.y-panel.z)/panel.y);
 if(pos.z<panel.w||abs(facing)<.12||any(greaterThan(abs(uv-.5),vec2(.5))))discard;
 float a=texture(letters,uv).r;
 if(a<.02)discard;
 ALBEDO=vec3(.94,.81,.58);ROUGHNESS=.86;ALPHA=a*.93;
}
