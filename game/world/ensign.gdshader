shader_type spatial;
render_mode cull_disabled;
uniform sampler2D flag:source_color,filter_linear_mipmap;
void vertex(){
 VERTEX.z+=UV.x*(sin(TIME*3.7-UV.x*10.)*.068+sin(TIME*2.1-UV.x*4.+UV.y)*.038);
 VERTEX.y-=UV.x*.086;
}
void fragment(){ALBEDO=texture(flag,UV).rgb;ROUGHNESS=.93;}
