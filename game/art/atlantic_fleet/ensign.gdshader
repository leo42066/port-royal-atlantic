shader_type spatial;
render_mode cull_disabled;
uniform int design=0;
uniform float phase=0.;
void vertex(){
	float u=UV.x;
	VERTEX.x+=.925;
	VERTEX.z+=u*(.18*sin(8.*u-4.1*phase)+.043*sin(18.*u-7.3*phase));
	VERTEX.y+=-.19-.14*u*u+.054*u*sin(10.*u-3.7*phase);
}
void fragment(){
	vec3 ivory=vec3(.74,.64,.46);vec3 red=vec3(.40,.045,.026);vec3 blue=vec3(.037,.075,.13);
	vec3 dye=ivory;
	if(design==0){dye=UV.y<.333?red:(UV.y>.666?blue:ivory);}
	else if(design==1){if(min(abs(UV.x-UV.y),abs(UV.x+UV.y-1.))<.079)dye=red;}
	else{if(abs(UV.x-.36)<.049||abs(UV.y-.5)<.102)dye=red;}
	ALBEDO=dye*(.97+.03*sin(UV.x*740.));ROUGHNESS=.98;BACKLIGHT=dye*.15;
}
