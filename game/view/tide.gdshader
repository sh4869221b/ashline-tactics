shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D swell : repeat_enable, filter_linear_mipmap;
uniform vec3 horizon : source_color = vec3(0.27,0.42,0.46);
varying vec2 sea;
void vertex() {
	sea = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}
void fragment() {
	vec2 uv = sea * vec2(0.052, 0.19);
	float w = texture(swell,uv+vec2(TIME*0.016,0.0)).r;
	float r = texture(swell,uv*vec2(1.36,2.1)-vec2(TIME*0.008,TIME*0.025)).r;
	float ripple = mix(w,r,0.47);
	float edge = pow(1.0-max(dot(NORMAL, VIEW),0.0),3.0);
	vec3 surface = mix(vec3(0.045,0.145,0.17),horizon,edge+0.16+ripple*0.19);
	ALBEDO = surface*(0.6+ripple*0.64);
	NORMAL = normalize(NORMAL+vec3((w-0.5)*0.15,(r-0.5)*0.14,0.0));
	ROUGHNESS = 0.13 + (r-0.5)*0.07;
	METALLIC = 0.35;
	SPECULAR = 0.85;
}
