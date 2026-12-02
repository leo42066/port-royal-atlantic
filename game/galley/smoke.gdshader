shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
varying vec4 tint;
void vertex(){
 tint=COLOR;
 MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz*length(MODEL_MATRIX[0].xyz),0.),vec4(INV_VIEW_MATRIX[1].xyz*length(MODEL_MATRIX[1].xyz),0.),vec4(INV_VIEW_MATRIX[2].xyz,0.),MODEL_MATRIX[3]);
}
void fragment(){
 vec2 p=UV-.5;
 float wobble=sin(UV.y*9.+TIME*1.3)*.07+sin(UV.x*15.-TIME)*.03;
 float alpha=1.-smoothstep(.05,.47,length(p+vec2(wobble,wobble*.6)));
 ALBEDO=vec3(.41,.38,.34);ALPHA=alpha*tint.a*.20;
}
