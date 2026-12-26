class_name ParkedCars
extends RefCounted
## Voitures garées le long des trottoirs (places générées : zone.parking). Seules les places proches
## du joueur ont leur voiture ; plus loin, elles disparaissent (on ne fait vivre que le voisinage).
## Une place est occupée ou non selon un tirage fixe ; une voiture qu'on prend devient une voiture
## ordinaire, et sa place reste vide tant que le joueur ne s'est pas éloigné.

const VEHICLES := preload("res://data/vehicles.gd")
## Voitures garées autour du joueur : apparaissent en deçà, disparaissent au-delà de FAR.
const NEAR := 85.0
const FAR := 120.0
## Au plus (les plus proches d'abord).
const MAX_CARS := 44
## Part des places occupées.
const FILL := 0.68
## Teintes courantes (blanc, gris, noir, bleus, rouge, beige, vert).
const COLORS := ["#f2f2ee", "#f2f2ee", "#b8bcc0", "#8a8f94", "#2a2c30", "#2a2c30", "#2f3f5f", "#9a2a2a",
	"#d8cdb4", "#4f6f8f", "#3f5f4a", "#6a6f78"]
const MIX := {"thalie": 5, "b802": 5, "koa": 4, "baroud": 3, "k3": 3, "valsette": 3, "copine": 2, "granit": 1, "mesange": 3, "foudre": 2, "eclair": 2, "tramontane": 3, "maquis": 1, "fleche": 1, "citadine": 4, "puce": 3, "garrigue": 3, "cigale": 2, "berline": 3, "comtesse": 1, "camionnette": 1, "pickup": 1}
## Le long des bordures : scooters surtout, quelques motos (étape 41).
const BIKES := {"libellule": 6, "rascasse": 2, "chevrette": 2}
const BIKE_COLORS := ["#c4473a", "#6f9a8a", "#e2c777", "#4f6f96", "#efe6d4", "#33404f", "#d9853b", "#7d9a55"]

## [[x, y, cap en degrés], …] ; un quatrième terme : une place de deux-roues, sur le trottoir.
var slots: Array = []
## indice de place → Vehicle
var cars := {}
## Places vidées (voiture prise) : indice → vrai, jusqu'à ce que le joueur soit loin.
var emptied := {}
## Places interdites pendant une course (indice → vrai) : la rue est vidée.
var shut := {}
var _spawn: Callable
var _remove: Callable
var _grid := {}
var _t := 0.0
## Où était le joueur au dernier passage : un bond (bus, train, réveil) garnit tout de suite son nouveau quartier.
var _was := Vector2.INF
const CELL := 32.0
const LEAP := 45.0


## spawn(def) -> Vehicle, remove(Vehicle).
func _init(defs: Array, spawn: Callable, remove: Callable) -> void:
	slots = defs
	_spawn = spawn
	_remove = remove
	for i in slots.size():
		var key := Vector2i(floori(slots[i][0] / CELL), floori(slots[i][1] / CELL))
		if not _grid.has(key):
			_grid[key] = []
		_grid[key].append(i)


## Place occupée ? Tirage fixe par place (la même rue a toujours les mêmes trous).
static func occupied(i: int) -> bool:
	return float(absi(hash(i * 7919 + 13)) % 1000) / 1000.0 < FILL


func near(p: Vector2, r: float) -> Array[int]:
	var out: Array[int] = []
	for x in range(floori((p.x - r) / CELL), floori((p.x + r) / CELL) + 1):
		for y in range(floori((p.y - r) / CELL), floori((p.y + r) / CELL) + 1):
			for i: int in _grid.get(Vector2i(x, y), []):
				if Vector2(slots[i][0], slots[i][1]).distance_to(p) < r:
					out.append(i)
	return out


## Le joueur prend une voiture garée : elle devient ordinaire.
func release(v: Vehicle) -> void:
	for i in cars:
		if cars[i] == v:
			cars.erase(i)
			emptied[i] = true
			v.kind = "extra"
			return


## La place est-elle à l'écran, voiture comprise ? Rien ne vient s'y garer d'un coup sous les yeux du joueur.
static func in_view(p: Vector2) -> bool:
	for d: Vector2 in [Vector2.ZERO, Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4)]:
		if ViewFrame.shows(p + d):
			return true
	return false


## À appeler régulièrement : garnit les places proches, retire les voitures lointaines.
## vehicles : toutes les voitures (une place où quelque chose est déjà garé reste libre).
func update(delta: float, player_pos: Vector2, vehicles: Array, force := false) -> void:
	force = force or _was.distance_to(player_pos) > LEAP
	_t -= delta
	if _t > 0.0 and not force:
		return
	_t = 0.5
	_was = player_pos
	# Loin : on retire (une voiture poussée loin de sa place devient ordinaire).
	for i in cars.keys():
		var v = cars[i]
		if not is_instance_valid(v):
			cars.erase(i)
			continue
		var home := Vector2(slots[i][0], slots[i][1])
		if v.occupied or v.pos2.distance_to(home) > 2.0:
			release(v)
			continue
		if home.distance_to(player_pos) > FAR:
			cars.erase(i)
			_remove.call(v)
	for i in emptied.keys():
		if Vector2(slots[i][0], slots[i][1]).distance_to(player_pos) > FAR:
			emptied.erase(i)
	if cars.size() >= MAX_CARS:
		return
	var list := near(player_pos, NEAR)
	list.sort_custom(func(a, b): return Vector2(slots[a][0], slots[a][1]).distance_squared_to(player_pos) \
		< Vector2(slots[b][0], slots[b][1]).distance_squared_to(player_pos))
	var made := false
	for i in list:
		if cars.size() >= MAX_CARS:
			break
		if made and not force:
			# Une voiture à la fois, la suivante dans un instant : pas d'à-coup.
			_t = 0.07
			break
		if cars.has(i) or emptied.has(i) or shut.has(i) or not occupied(i):
			continue
		var p := Vector2(slots[i][0], slots[i][1])
		var free := true
		for o in vehicles:
			if (o as Vehicle).pos2.distance_squared_to(p) < (9.0 if slots[i].size() < 4 else 2.0):
				free = false
				break
		if not free or not force and in_view(p):
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = i * 31 + 5
		var bike: bool = slots[i].size() > 3
		var paint: Array = BIKE_COLORS if bike else COLORS
		cars[i] = _spawn.call({"id": "g%d" % i, "kind": "parked", "style": VEHICLES.pick(BIKES if bike else MIX, rng),
			"color": paint[rng.randi() % paint.size()], "x": p.x, "y": p.y, "heading": float(slots[i][2])})
		made = true
