class_name BlobShadow
extends RefCounted
## Ombre de contact douce sous les figurines et les véhicules (façon maquette) : une tache sombre
## posée au sol, floue sur les bords. Le mode Compatibility n'a pas d'occlusion ambiante :
## sans elle, personnages et voitures ont l'air de flotter.

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float opacity = 0.42;
// Demi-taille (x, y) et rayon d'arrondi : 0,5 / 0,5 / 0,5 = disque.
uniform vec2 half_size = vec2(0.5, 0.5);
uniform float radius = 0.5;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * half_size;
	vec2 q = abs(p) - (half_size - vec2(radius));
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	float a = 1.0 - smoothstep(-radius * 0.9, 0.0, d);
	ALBEDO = vec3(0.08, 0.06, 0.12);
	ALPHA = a * opacity;
}
"""

static var _shader: Shader
static var _mats := {}


## Tache au sol de size (longueur x, largeur z) ; round : 1 = ovale, plus petit = rectangle arrondi.
static func make(size: Vector2, opacity := 0.42, round := 1.0) -> MeshInstance3D:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var key := "%s:%s:%s" % [size, opacity, round]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = _shader
		var h := Vector2(0.5, 0.5 * size.y / size.x)
		m.set_shader_parameter("half_size", h)
		m.set_shader_parameter("radius", minf(h.x, h.y) * round)
		m.set_shader_parameter("opacity", opacity)
		m.render_priority = -1
		_mats[key] = m
	var q := PlaneMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _mats[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.03
	mi.name = "BlobShadow"
	return mi
