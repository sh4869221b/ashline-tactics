shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D swell : repeat_enable, filter_linear_mipmap;
uniform vec3 horizon : source_color = vec3(0.27,0.42,0.46);
uniform vec3 reflected_sun = vec3(0.96,0.79,0.58);
uniform float warmth = 0.55;
varying vec2 sea;
void vertex() {
	sea = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}
void fragment() {
	// Three bands of moving wavelets, two opposing currents and a long swell.
	vec2 uv = sea*0.052;
	float t = TIME*0.48;
	vec2 flow = vec2(t*0.037,-t*0.017);
	float a = texture(swell,uv*vec2(0.96,1.48)+flow).r;
	float b = texture(swell,uv.yx*vec2(4.12,1.23)-flow*1.57+vec2(a*0.084,0.13)).r;
	float c = texture(swell,uv*vec2(4.5,9.64)+flow*vec2(2.8,1.43)+b*0.041).r;
	float swell_y = sin(sea.y*1.51+sea.x*0.36+t*1.63+a*1.73)*0.013;
	float height = a*0.125+b*0.056+c*0.021+swell_y;
	vec3 tangent_x = vec3(dFdx(sea.x),dFdx(height),dFdx(sea.y));
	vec3 tangent_z = vec3(dFdy(sea.x),dFdy(height),dFdy(sea.y));
	vec3 n = normalize(cross(tangent_x,tangent_z));
	n *= sign(n.y);
	n = normalize(mix(vec3(0.0,1.0,0.0),n,0.61));
	vec3 eye = normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 ref = reflect(-eye,n);
	float grazing = 0.026+0.974*pow(1.0-clamp(dot(n,eye),0.0,1.0),4.15);
	float glint = pow(clamp(dot(ref,normalize(vec3(-0.54,0.74,-0.42))),0.0,1.0),95.0);
	vec3 trough = vec3(0.024,0.095,0.12);
	vec3 crest = vec3(0.071,0.248,0.26);
	vec3 water = mix(trough,crest,smoothstep(0.13,0.89,0.65*a+0.35*b));
	float light = clamp(0.5+0.36*ref.y+0.27*ref.x,0.0,1.0);
	vec3 clouds = mix(horizon,horizon*vec3(0.46,0.67,0.84),light);
	// A dark waterline and irregular foam where water meets the quay.
	vec2 edge = abs(sea)-vec2(16.4,14.35);
	float distance_to_wall = length(max(edge,vec2(0.0)))+min(max(edge.x,edge.y),0.0);
	float runoff = 1.0-smoothstep(0.07,1.46,abs(distance_to_wall)+0.28*b);
	float foam = runoff*smoothstep(0.48,0.79,0.51*b+0.49*c);
	water *= 1.0-0.54*runoff;
	water = mix(water,vec3(0.47,0.62,0.60),foam*0.81);
	ALBEDO = mix(water,clouds,grazing*0.43);
	EMISSION = clouds*(0.031+grazing*0.14)+reflected_sun*glint*warmth*0.41;
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
	ROUGHNESS = 0.153+(c-0.5)*0.09+foam*0.33;
	METALLIC = 0.19;
	SPECULAR = 0.78;
}
