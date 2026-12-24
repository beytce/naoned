shader_type spatial;
render_mode specular_disabled, cull_back;
// La mer (étape 35) : une eau de jouet, claire. Le fond se voit près du bord puis se perd dans le bleu ;
// une large bande d'écume suit le rivage, la lumière dessine un réseau au fond, et des paquets de reflets
// blancs glissent à la surface. Profondeur et distance au bord : SeaMap.
uniform vec3 shallow : source_color = vec3(0.30, 0.72, 0.74);
uniform vec3 deep : source_color = vec3(0.10, 0.42, 0.62);
uniform sampler2D sea_map : filter_linear, repeat_disable, hint_default_white;
uniform vec4 area = vec4(-640.0, -260.0, 1680.0, 760.0);
uniform sampler2D under_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
// Rendu du navigateur : l'image déjà dessinée y est rangée autrement (voir WorldBuilder).
uniform float plain_screen = 0.0;
uniform float strength = 1.0;
uniform float night = 0.0;
uniform float rain = 0.0;
varying vec3 wpos;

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

// Réseau de lumière : deux trames de crêtes fines, ondulées, qui se croisent.
float web(vec2 p, float t) {
	p += 0.9 * vec2(noise(p * 0.5 + t * 0.21), noise(p * 0.5 - t * 0.18 + 9.0));
	float a = 1.0 - abs(noise(p * 0.42 + t * 0.07) * 2.0 - 1.0);
	float b = 1.0 - abs(noise(p * 0.42 + vec2(31.0, 7.0) - t * 0.06) * 2.0 - 1.0);
	return pow(a, 9.0) + pow(b, 9.0);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME;
	vec2 m = texture(sea_map, (p - area.xy) / area.zw).rg;
	float depth = m.r * 3.0;
	float shore = m.g * 16.0;
	float far = 1.0 - smoothstep(70.0, 170.0, length(VERTEX));

	// Ce qu'on voit à travers : le fond, à peine déformé par les vagues, teinté par l'épaisseur d'eau.
	vec2 bend = vec2(noise(p * 1.4 + t * 0.5), noise(p * 1.4 + 13.0 - t * 0.45)) - 0.5;
	vec3 bed = textureLod(under_tex, SCREEN_UV + bend * 0.006 * smoothstep(0.1, 1.0, depth), 0.0).rgb;
	bed = mix(bed, pow(bed, vec3(2.2)), plain_screen);
	float thickw = depth * 1.15;
	vec3 through = exp(-thickw * vec3(1.05, 0.26, 0.24));
	float body = smoothstep(0.15, 2.3, depth);
	float broad = noise(p * 0.06 + t * 0.02) * 0.6 + noise(p * 0.17 - t * 0.03) * 0.4;
	vec3 c = mix(shallow, deep, body);
	c *= 0.84 + 0.34 * broad;
	float haze = 1.0 - exp(-thickw * 0.55);

	// Lumière au fond, plus vive là où c'est peu profond.
	float net = web(p * 1.15, t) * mix(0.34, 0.13, body) * far * (1.0 - rain) * (1.0 - night * 0.7);
	bed *= 1.0 + net * strength * 3.2;
	c += vec3(0.6, 0.9, 0.8) * net * strength * 0.45;

	// Reflets blancs : de petits paquets serrés, étirés est-ouest, qui se défont et se reforment.
	vec2 q = p + 0.7 * vec2(noise(p * 0.6 + t * 0.3), noise(p * 0.6 + 5.0 - t * 0.25));
	float clump = smoothstep(0.62, 0.8, noise(p * vec2(0.13, 0.17) + vec2(t * 0.05, -t * 0.03)));
	float bits = noise(q * vec2(1.9, 2.8) + vec2(t * 0.35, -t * 0.2));
	float glint = smoothstep(0.73, 0.82, bits * (0.72 + 0.34 * clump)) * clump * smoothstep(1.5, 4.0, shore);
	glint *= far * (1.0 - rain * 0.8);

	// Écume du rivage : une bande épaisse au bord festonné qui avance et recule, puis des filets.
	float breathe = sin(t * 0.7 + noise(p * 0.05) * 12.0) * 0.35;
	float lobes = noise(p * 0.34 + vec2(0.0, t * 0.06)) * 1.5 + noise(p * 0.95 - t * 0.09) * 0.7;
	float edge = 1.15 + breathe + lobes;
	float foam = 1.0 - smoothstep(edge - 0.55, edge + 0.12, shore);
	float marble = noise(p * 1.25 + vec2(t * 0.12, -t * 0.16)) * 0.65 + noise(p * 2.9 - t * 0.14) * 0.35;
	float thick = foam * mix(0.78, 1.0, smoothstep(0.32, 0.62, marble));
	float veil = (1.0 - smoothstep(edge + 0.2, edge + 2.0, shore)) * smoothstep(0.52, 0.66, marble) * 0.45;
	thick = max(thick, veil * far);
	vec3 froth = mix(vec3(0.62, 0.86, 0.87), vec3(0.97, 1.0, 0.98), smoothstep(0.38, 0.66, marble));
	c = mix(c, froth, thick * 0.92);
	haze = max(haze, thick * 0.95);

	// La nuit, un bleu d'encre ; la lune garde quelques reflets.
	c = mix(c, vec3(dot(c, vec3(0.3, 0.45, 0.25))) * vec3(0.42, 0.72, 1.2), night * 0.72);
	c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(0.85, 0.98, 1.05), rain * 0.45);
	// Au large, le fond ne se voit plus du tout (le bord de la carte non plus).
	float open_sea = max(smoothstep(322.0, 334.0, p.y), max(smoothstep(856.0, 868.0, p.x), 1.0 - smoothstep(-598.0, -586.0, p.x)));
	haze = mix(haze, 1.0, open_sea);
	ALBEDO = c * haze;
	EMISSION = bed * through * (1.0 - haze) + vec3(1.0, 0.99, 0.94) * glint * mix(1.1, 0.2, night);
	ROUGHNESS = 0.4;
}
