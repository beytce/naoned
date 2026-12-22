shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// Autour de quelqu'un dans l'eau : un collier d'écume, des ronds qui s'écartent et, quand il avance,
// deux moustaches blanches qui s'ouvrent derrière lui.
uniform float speed = 0.0;
uniform float heading = 0.0;
uniform float under = 0.0;
uniform float night = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1137));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 5.2;
	float r = length(p);
	float n = noise(p * 3.1 + vec2(TIME * 0.7, -TIME * 0.5)) - 0.5;
	// Repère du nageur : x devant, y à droite.
	vec2 q = mat2(vec2(cos(heading), -sin(heading)), vec2(sin(heading), cos(heading))) * p;
	float go = clamp(speed / 3.0, 0.0, 1.0);
	float collar = smoothstep(0.13, 0.03, abs(r - 0.46 - n * 0.22)) * (1.0 - under);
	float wave = fract(TIME * 0.55);
	float ring = 0.0;
	for (int i = 0; i < 2; i++) {
		float w = fract(wave + float(i) * 0.5);
		ring += smoothstep(0.09, 0.0, abs(r - 0.4 - w * 1.7 - n * 0.12)) * (1.0 - w) * 0.6;
	}
	ring *= mix(1.0, 0.35, go);
	float back = max(0.0, 0.25 - q.x);
	float arm = abs(abs(q.y) - 0.3 - back * 0.55 + n * 0.3);
	float wake = smoothstep(0.17, 0.02, arm) * smoothstep(-0.1, 0.15, back) * (1.0 - smoothstep(0.7, 2.2, back)) * go * (1.0 - under);
	float a = clamp(collar * 0.75 + ring * 0.5 + wake * 0.9, 0.0, 1.0) * (1.0 - smoothstep(2.1, 2.6, r));
	ALBEDO = mix(vec3(0.93, 1.0, 1.0), vec3(0.3, 0.42, 0.6), night * 0.7);
	ALPHA = a;
}
