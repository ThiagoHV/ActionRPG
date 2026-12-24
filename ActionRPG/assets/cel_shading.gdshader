shader_type spatial;

uniform vec4 albedo_color : source_color = vec4(0.32, 0.36, 0.46, 1.0);
uniform float shadow_threshold : hint_range(0.0, 1.0) = 0.15;
uniform float shadow_smoothness : hint_range(0.01, 0.25) = 0.08;
uniform vec3 shadow_tint : source_color = vec3(0.45, 0.48, 0.65);
uniform vec3 rim_color : source_color = vec3(0.98, 0.76, 0.44);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.35;

void fragment() {
	ALBEDO = albedo_color.rgb;
	ROUGHNESS = 0.85;
}

void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	float cel = smoothstep(shadow_threshold - shadow_smoothness, shadow_threshold + shadow_smoothness, ndl * ATTENUATION);
	vec3 shaded = mix(shadow_tint, vec3(1.0), cel);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * shaded / PI;

	float rim = 1.0 - max(dot(NORMAL, VIEW), 0.0);
	rim = smoothstep(0.62, 0.78, rim) * ndl;
	SPECULAR_LIGHT += rim_color * rim * rim_strength;
}
