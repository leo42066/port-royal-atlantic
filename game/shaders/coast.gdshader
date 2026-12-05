shader_type spatial;
render_mode cull_disabled;
global uniform vec3 chart_origin;
uniform vec2 terrain_origin;
uniform vec2 terrain_size;
uniform sampler2D relief : filter_linear,repeat_disable;
uniform sampler2D cover : source_color,filter_linear_mipmap,repeat_enable;
varying vec3 realpos;
float ground(vec2 p){return textureLod(relief,((p-terrain_origin)/12.+.5)/terrain_size,0.).r*255./1.55-15.;}
void vertex(){
 vec2 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz+chart_origin.xz;
 VERTEX.y=ground(p);realpos=vec3(p.x,VERTEX.y,p.y);
 NORMAL=normalize(vec3(ground(p-vec2(12.,0))-ground(p+vec2(12.,0)),24.,ground(p-vec2(0,12.))-ground(p+vec2(0,12.))));
}
void fragment(){
 vec3 tex=texture(cover,realpos.xz*.015).rgb;
 vec3 green=mix(vec3(.115,.17,.068),vec3(.22,.27,.12),smoothstep(0.,85.,realpos.y));
 vec3 base=mix(vec3(.31,.24,.135),green,smoothstep(.5,3.8,realpos.y));
 ALBEDO=base*(.59+tex*1.24);ROUGHNESS=.91;
}
