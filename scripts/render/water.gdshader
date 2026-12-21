// Mer « jouet » (étape 20) : turquoise, vaguelettes dessinées en lignes claires qui ondulent,
// reflet qui bouge, scintillements de soleil. L'écume au bord des quais, des rochers et du sable
// est peinte par le shader du décor à la ligne d'eau (la texture de profondeur n'est pas
// utilisable en mode Compatibility : l'image devenait noire).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec3 deep : source_color = vec3(0.10, 0.45, 0.62);
uniform vec3 shallow : source_color = vec3(0.33, 0.80, 0.80);
uniform vec3 foam : source_color = vec3(0.97, 0.98, 1.0);
uniform float night = 0.0;
uniform float rain = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.6 + noise(p * 2.1 + 3.7) * 0.3 + noise(p * 4.3 + 1.3) * 0.1;
}

void fragment() {
	vec2 g = wpos.xz;
	float t = TIME;
	// Épaisseur d'eau entre la surface et le fond, vue depuis la caméra.
	float thick = 10.0;
	float shore = 0.0;
	vec3 c = mix(deep, shallow, shore * 0.85);
	// Vaguelettes : lignes claires qui ondulent (contours d'un bruit qui défile).
	vec2 flow = g * 0.22 + vec2(t * 0.05, t * 0.03);
	float n = fbm(flow) + 0.25 * sin(g.x * 0.3 + t * 0.8) * 0.2;
	float lines = 0.0;
	for (int k = 0; k < 3; k++) {
		float lv = 0.35 + float(k) * 0.15;
		lines += 1.0 - smoothstep(0.0, 0.018, abs(n - lv));
	}
	c = mix(c, c + vec3(0.18, 0.22, 0.2), clamp(lines, 0.0, 1.0) * 0.55);
	// Écume au bord : bande blanche festonnée qui respire.
	float edge = noise(g * 1.4 + t * 0.4) * 0.5 + 0.5 * sin(t * 1.6 + g.x * 0.7 + g.y * 0.5);
	float fo = 1.0 - smoothstep(0.25 + 0.35 * edge, 0.75 + 0.4 * edge, thick);
	float ring = (1.0 - smoothstep(0.03, 0.09, abs(thick - (1.2 + 0.4 * sin(t * 1.3 + g.x * 0.2))))) * shore;
	fo = max(fo, ring * 0.7);
	c = mix(c, foam, clamp(fo, 0.0, 1.0));
	// Scintillements de soleil (moins la nuit).
	vec2 sg = g * 2.5;
	vec2 cell = floor(sg);
	float dot_ = 1.0 - smoothstep(0.06, 0.12, length(fract(sg) - 0.5));
	float tw = step(0.993, hash(cell + floor(t * 1.5))) * dot_ * (1.0 - night) * (1.0 - fo);
	c *= mix(1.0, 0.55, night);
	ALBEDO = c;
	ALPHA = mix(0.82, 1.0, max(fo, 1.0 - shore * 0.6));
	ROUGHNESS = 0.42 + rain * 0.2;
	SPECULAR = 0.3;
	// Normale qui ondule pour le reflet.
	float e = 0.1;
	vec2 drift = vec2(t * 0.1, t * 0.06);
	float h0 = fbm(g * 0.44 + drift);
	float hx = fbm((g + vec2(e, 0.0)) * 0.44 + drift);
	float hz = fbm((g + vec2(0.0, e)) * 0.44 + drift);
	vec3 b = vec3(-(hx - h0) / e, 1.0, -(hz - h0) / e);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(b.x * 0.08, 1.0, b.z * 0.08)), 0.0)).xyz);
	EMISSION = vec3(1.0, 0.97, 0.85) * tw * 0.9 + c * 0.05;
}
