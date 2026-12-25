class_name Settings
## Réglages du joueur (menu Options), gardés à part de la partie dans user://settings.cfg :
## volumes, caméra, vibrations, taille du texte, aides à la conduite, course, emplacement de sauvegarde.

const PATH := "user://settings.cfg"
const BUSES := ["Musique", "Effets", "Ambiance"]

## Volumes 0…1 par piste.
static var volume := {"Musique": 0.7, "Effets": 0.9, "Ambiance": 0.8}
## Zoom de la vue (la caméra ne tourne jamais) : 0,8 tout près, 1 normal, 2,4 très loin (CameraRig.zoom_by).
static var cam_zoom := 1.0
## À pied, le cadre glisse vers où l'on va (étape 39) ; sinon il reste centré sur le personnage.
static var cam_ahead := true
## Conduite : « wheel » (gauche / droite tournent le volant, étape 42) ou « point » (le stick montre où aller).
static var steering := "wheel"
## Vibrations de la manette.
static var rumble := true
## Taille du texte de l'interface (1 = normal, jusqu'à 1,4).
static var text_scale := 1.0
## Course : « hold » (maintenir le bouton) ou « toggle » (un appui pour courir, un autre pour marcher ;
## la course s'arrête aussi quand on lâche le stick).
static var run_mode := "hold"
## Emplacement de sauvegarde utilisé (1…3).
static var slot := 1
## Qualité choisie (-1 = automatique).
static var quality := -1
## Flou maquette : 0 (aucun) … 1 (normal) … 1,5 (fort).
static var blur := 1.0
## Compteur d'images par seconde à l'écran.
static var show_fps := false
static var _loaded := false
## Au prochain lancement de la scène : "" = écran titre, "play" = directement en jeu,
## "create" = création du personnage (nouvelle partie). Pas sauvegardé.
static var boot := ""


static func load_settings() -> void:
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	for b in BUSES:
		volume[b] = clampf(float(cf.get_value("audio", b, volume[b])), 0.0, 1.0)
	cam_zoom = clampf(float(cf.get_value("camera", "zoom", cf.get_value("camera", "far", cam_zoom))), 0.8, 2.4)
	cam_ahead = bool(cf.get_value("camera", "ahead", cam_ahead))
	# (L'ancien réglage « steering » gardait « point » même chez qui n'avait rien choisi : on ne le relit pas.)
	steering = "point" if String(cf.get_value("controls", "drive", steering)) == "point" else "wheel"
	rumble = bool(cf.get_value("controls", "rumble", rumble))
	run_mode = "toggle" if String(cf.get_value("controls", "run_mode", run_mode)) == "toggle" else "hold"
	text_scale = clampf(float(cf.get_value("display", "text_scale", text_scale)), 1.0, 1.4)
	quality = clampi(int(cf.get_value("display", "quality", quality)), -1, 2)
	blur = clampf(float(cf.get_value("display", "blur", blur)), 0.0, 1.5)
	show_fps = bool(cf.get_value("display", "show_fps", show_fps))
	slot = clampi(int(cf.get_value("game", "slot", slot)), 1, 3)


static func save_settings() -> void:
	var cf := ConfigFile.new()
	for b in BUSES:
		cf.set_value("audio", b, volume[b])
	cf.set_value("camera", "zoom", cam_zoom)
	cf.set_value("camera", "ahead", cam_ahead)
	cf.set_value("controls", "drive", steering)
	cf.set_value("controls", "rumble", rumble)
	cf.set_value("controls", "run_mode", run_mode)
	cf.set_value("display", "text_scale", text_scale)
	cf.set_value("display", "quality", quality)
	cf.set_value("display", "blur", blur)
	cf.set_value("display", "show_fps", show_fps)
	cf.set_value("game", "slot", slot)
	cf.save(PATH)


## Crée les pistes audio (une fois) et applique les volumes.
static func apply_audio() -> void:
	for b in BUSES:
		var i := AudioServer.get_bus_index(b)
		if i < 0:
			AudioServer.add_bus()
			i = AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
		var v: float = volume[b]
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(i, v <= 0.001)


## Piste d'un son : « Musique », « Effets » ou « Ambiance » (la piste existe même avant apply_audio).
static func bus(name: String) -> String:
	if AudioServer.get_bus_index(name) < 0:
		apply_audio()
	return name
