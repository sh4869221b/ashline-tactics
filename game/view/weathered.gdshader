shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grit : repeat_enable, filter_linear_mipmap;
uniform float rain : hint_range(0.0,1.0) = 0.45;
uniform bool paving = false;
uniform bool tailored = false;
varying vec3 wp;
varying vec3 wn;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
	wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 st = wp.xz + wp.y * vec2(0.241, 0.93);
	vec3 n = normalize(wn);
	if(abs(n.y) < 0.54) {
		st = vec2(wp.x * 0.94 + wp.z * 0.63, wp.y);
	}
	if(tailored) {
		// Work in component space so the weave follows the moving joint.
		st = local_pos.xy+local_pos.z*vec2(0.65,0.28);
		st *= 7.4;
	}
	float fine = texture(grit,st*1.98).r;
	float grain = texture(grit,st*0.43).r;
	float patch = texture(grit,st*0.079).r;
	float stain = texture(grit,st*vec2(0.51,0.048)).r;
	float finish = COLOR.a;
	vec3 base = COLOR.rgb;
	if(!OUTPUT_IS_SRGB) {
		base = pow(base,vec3(2.2));
	}
	float dust = (fine-0.5)*0.24 + (grain-0.5)*0.22 + (patch-0.5)*0.20;
	if(!tailored) {
		dust += (stain-0.56) * 0.26;
	}
	float wet = smoothstep(0.33,0.69,patch*0.73+grain*0.27)*rain*max(0.0,n.y);
	float rough = clamp(finish,0.23,0.84);
	if(paving && n.y>0.75) {
		// Narrow tar seams, mineral flecks and low pools along the street.
		vec2 seam = abs(fract((wp.xz+vec2(0.002,0.001))/2.05)-vec2(0.5));
		float edge = max(seam.x,seam.y);
		dust -= smoothstep(0.479,0.5,edge)*0.19;
		dust += (fine-0.5)*0.24+(patch-0.5)*0.26;
		wet = smoothstep(0.44,0.56,0.78*patch+0.22*grain)*rain;
		base = mix(base,base*vec3(0.6,0.73,0.85),wet)*0.82;
		rough = mix(0.86,0.15,wet);
	} else {
		rough = mix(rough,rough*0.48,wet);
		base *= 0.88;
	}
	if(tailored) {
		float fibers = cos(st.x*183.0+st.y*16.0)*cos(st.y*239.0-st.x*27.0);
		float weave = 1.0-smoothstep(0.003,0.029,length(fwidth(st)));
		float rub = smoothstep(0.68,0.77,fine*0.58+grain*0.42);
		float cloth = smoothstep(0.59,0.92,finish);
		dust = dust*0.61+fibers*weave*cloth*0.15;
		base = mix(base,vec3(0.64,0.62,0.53),rub*0.25);
		base *= 0.94+0.058*cloth;
		rough = mix(rough,0.91,cloth*0.82);
	}
	ALBEDO = base * max(0.44,1.0+dust);
	METALLIC = finish < 0.45 ? 0.38 : 0.035;
	ROUGHNESS = clamp(rough+(grain-0.5)*0.12,0.07,1.0);
	SPECULAR = 0.43;
	// Reflection from the sky, quay and panes of a curved face seal.
	// Encoded finish 0.12 is reserved for coated glass on suit meshes.
	if(tailored && finish > 0.095 && finish < 0.145) {
		vec3 sky_ray = normalize(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL));
		float horizon = smoothstep(-0.025,0.04,sky_ray.y);
		float rim = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),2.5);
		float glint = pow(max(0.0,dot(sky_ray,normalize(vec3(-0.38,0.43,0.82)))),90.0);
		vec3 skylight = mix(vec3(0.38,0.54,0.59),vec3(0.11,0.24,0.34),
			clamp(sky_ray.y*1.34,0.0,1.0));
		vec3 quay = vec3(0.045,0.097,0.106)*(0.62+0.53*fine);
		float gantry = smoothstep(0.53,0.95,cos(sky_ray.x*21.0));
		float shape = 1.0-0.59*gantry*(1.0-smoothstep(-0.05,0.35,sky_ray.y));
		vec3 reflected = mix(quay,skylight,horizon)*shape;
		ALBEDO = base*0.13;
		METALLIC = 0.84;
		ROUGHNESS = 0.082;
		EMISSION = reflected*(0.39+rim*0.36)+vec3(0.86,0.66,0.41)*glint;
	}
	if(finish < 0.07) {
		ALBEDO = base*0.52;
		EMISSION = base*1.5;
		ROUGHNESS = 0.28;
	}
}
