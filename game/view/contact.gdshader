shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
void fragment() {
	vec2 q = abs(UV*2.0-1.0);
	float d = pow(pow(q.x,3.0)+pow(q.y,3.0),1.0/3.0);
	float occ = 1.0-smoothstep(0.16,1.0,d);
	ALBEDO = vec3(0.012,0.022,0.029);
	ALPHA = 0.65*occ;
}
