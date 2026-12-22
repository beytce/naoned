// Vitres : légèrement teintées, on voit le conducteur ; le ciel s'y reflète. cracked : fêlées (0…1).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

uniform vec3 sky : source_color = vec3(0.72, 0.84, 0.95);
uniform float cracked = 0.0;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float f = 0.05 + 0.75 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5);
	// Grand reflet en biais, comme peint sur le verre.
	float band = smoothstep(0.02, 0.05, fract((local.x + local.z * 0.6 + local.y * 0.9) * 0.9) - 0.42) * smoothstep(0.22, 0.19, fract((local.x + local.z * 0.6 + local.y * 0.9) * 0.9) - 0.42);
	float up = smoothstep(-0.05, 0.3, r.y);
	float web = 0.0;
	if (cracked > 0.0) {
		vec2 q = vec2(local.x + local.z, local.y) * 9.0;
		float a = atan(q.y - 7.0, q.x) * 9.0;
		web = max(smoothstep(0.86, 0.98, abs(sin(a + sin(length(q) * 2.0)))), smoothstep(0.9, 0.99, sin(length(q - vec2(0.0, 7.0)) * 5.0))) * cracked;
	}
	ALBEDO = mix(vec3(0.05, 0.075, 0.085), vec3(0.75, 0.82, 0.86), web * 0.9 + cracked * 0.25);
	EMISSION = sky * (f * up + band * 0.07 * up);
	ALPHA = clamp(0.3 + f * 0.6 + band * 0.05 + web * 0.5 + cracked * 0.25, 0.0, 0.95);
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
}
