shader_type canvas_item;
// L'œil à la longue-vue : deux ronds qui se touchent, tout le reste est noir. open : 0 fermé, 1 ouvert.
uniform float open = 0.0;
uniform float aspect = 1.777;

void fragment() {
	vec2 q = (UV - 0.5) * vec2(aspect, 1.0);
	float r = 0.47 * smoothstep(0.0, 1.0, open);
	float d = min(length(q - vec2(0.29, 0.0)), length(q + vec2(0.29, 0.0)));
	float edge = smoothstep(r - 0.05, r + 0.006, d);
	// Un cerne de verre bleuté juste avant le noir.
	float rim = smoothstep(r - 0.09, r - 0.03, d) * (1.0 - edge);
	COLOR = vec4(mix(vec3(0.05, 0.12, 0.16), vec3(0.015, 0.015, 0.03), edge), max(edge, rim * 0.35));
}
