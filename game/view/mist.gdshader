shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;
uniform sampler2D billows : filter_linear_mipmap, repeat_enable;
uniform vec3 vapor : source_color = vec3(0.8,0.84,0.84);
uniform float strength = 0.23;
varying vec2 base;
varying float density;
void vertex() {
	vec2 id = VERTEX.xz;
	float height = UV2.y;
	float width = UV2.x;
	float phase = id.x*6.71+id.y*1.9;
	vec3 side = vec3(INV_VIEW_MATRIX[0].x,0.0,INV_VIEW_MATRIX[0].z);
	vec3 center = VERTEX;
	vec2 uv = UV*vec2(0.5,0.5);
	center.x += sin(TIME*0.096+phase)*0.9;
	center.y += sin(TIME*0.16+phase)*0.19;
	center += side*width*uv.x;
	center.y += height*uv.y;
	float far_enough = smoothstep(4.0,11.0,distance(center,CAMERA_POSITION_WORLD));
	base = vec2(uv.x,uv.y*0.57)+0.131*id;
	density = strength*far_enough*(0.84+0.15*sin(phase+TIME*0.34));
	VERTEX = center;
}
void fragment() {
	vec2 drift = vec2(-TIME*0.025,-TIME*0.009);
	float a = texture(billows,base*0.65+drift).r;
	float b = texture(billows,base*1.64+drift*1.44+vec2(0.061,a*0.096)).r;
	float border = 1.0-smoothstep(0.11,1.0,length(UV));
	float cloud = smoothstep(0.23,0.77,0.6*a+0.4*b);
	ALBEDO = vapor*mix(0.78,1.02,b);
	ALPHA = border*density*cloud;
}
