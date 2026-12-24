class_name Iris
extends CanvasLayer
## L'image qui se referme en cercle sur le personnage quand il passe la porte d'un grand intérieur (étape 41), puis se
## rouvre autour de lui de l'autre côté. Sous l'interface, au-dessus du monde.

var _rect := ColorRect.new()
var _mat := ShaderMaterial.new()
## 1 : grand ouvert (rien à dessiner) ; 0 : tout noir.
var open := 1.0

const CODE := "shader_type canvas_item;
uniform vec2 at = vec2(0.5);
uniform float radius = 2.0;
uniform float ratio = 1.6;
void fragment() {
	vec2 d = (UV - at) * vec2(ratio, 1.0);
	float r = length(d);
	// Un bord net, cerné d'un fin liseré crème qui s'éteint : comme le diaphragme d'une longue-vue.
	float hole = smoothstep(radius - 0.004, radius + 0.004, r);
	float edge = smoothstep(radius + 0.02, radius + 0.004, r) * hole * step(0.01, radius);
	COLOR = vec4(mix(vec3(0.055, 0.045, 0.075), vec3(0.93, 0.86, 0.7), edge * 0.35), hole);
}"


func _init() -> void:
	layer = 1
	name = "Iris"
	var sh := Shader.new()
	sh.code = CODE
	_mat.shader = sh
	_rect.material = _mat
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.visible = false
	add_child(_rect)


## p : où est le personnage à l'écran (pixels).
func show_at(p: Vector2, k: float) -> void:
	open = k
	_rect.visible = k < 1.0
	if not _rect.visible:
		return
	var size := get_viewport().get_visible_rect().size
	_mat.set_shader_parameter("at", p / size)
	_mat.set_shader_parameter("ratio", size.x / size.y)
	# De la diagonale jusqu'à rien, avec un temps d'arrêt quand il ne reste que lui.
	var full := size.length() / size.y * 1.05
	_mat.set_shader_parameter("radius", 0.0 if k <= 0.0 else lerpf(0.05, full, pow(k, 2.2)) * smoothstep(0.0, 0.12, k))
