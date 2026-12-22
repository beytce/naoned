extends SceneTree
## Fabrique la trame des sols (assets/textures/ground_noise.png), par calcul : rien de repris.
## Une image carrée qui se répète, lue par le shader du décor :
##   rouge = grandes taches douces, vert = autres taches, bleu = distance aux fissures, alpha = grain.
## Lancer : godot --headless -s tools/make_ground_noise.gd (puis --import)

const SIZE := 256


func _initialize() -> void:
	var layers: Array[Image] = [
		_layer(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 11, 0.018, 4),
		_layer(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 47, 0.03, 3),
		_layer(FastNoiseLite.TYPE_CELLULAR, 5, 0.035, 0),
		_layer(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 83, 0.16, 2),
	]
	var out := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			out.set_pixel(x, y, Color(layers[0].get_pixel(x, y).r, layers[1].get_pixel(x, y).r,
				layers[2].get_pixel(x, y).r, layers[3].get_pixel(x, y).r))
	DirAccess.make_dir_recursive_absolute("res://assets/textures")
	out.save_png("res://assets/textures/ground_noise.png")
	print("ground_noise.png : %d × %d" % [SIZE, SIZE])
	quit()


func _layer(type: FastNoiseLite.NoiseType, rng_seed: int, freq: float, octaves: int) -> Image:
	var n := FastNoiseLite.new()
	n.noise_type = type
	n.seed = rng_seed
	n.frequency = freq
	if octaves > 0:
		n.fractal_octaves = octaves
	else:
		# Cellules : 0 sur la frontière entre deux cellules (la fissure), plus clair au milieu.
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		n.cellular_jitter = 1.0
		n.domain_warp_enabled = true
		n.domain_warp_amplitude = 14.0
		n.domain_warp_frequency = 0.05
	return n.get_seamless_image(SIZE, SIZE)
