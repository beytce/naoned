class_name StreetSide
extends RefCounted
## La ville t'interpelle (étape 41) : de temps en temps, quand tout est calme, une scène se monte hors de la vue du joueur,
## sur son chemin. Il s'en mêle ou il passe. Une seule à la fois ; elle s'éteint d'elle-même s'il s'éloigne.
## Les scènes : scripts/game/encounters/ ; quand, où et combien : data/encounters.gd.

const DATA := preload("res://data/encounters.gd")
const SCENES := {
	"snatch": preload("res://scripts/game/encounters/snatch.gd"),
	"hitch": preload("res://scripts/game/encounters/hitch.gd"),
	"breakdown": preload("res://scripts/game/encounters/breakdown.gd"),
	"tourist": preload("res://scripts/game/encounters/tourist.gd"),
	"snapshot": preload("res://scripts/game/encounters/snapshot.gd"),
	"groom": preload("res://scripts/game/encounters/groom.gd"),
	"drift": preload("res://scripts/game/encounters/drift.gd"),
	"cat": preload("res://scripts/game/encounters/cat.gd"),
	"brawl": preload("res://scripts/game/encounters/brawl.gd"),
	"racket": preload("res://scripts/game/encounters/racket.gd"),
	"spill": preload("res://scripts/game/encounters/spill.gd"),
	"fugitive": preload("res://scripts/game/encounters/fugitive.gd"),
	"briefcase": preload("res://scripts/game/encounters/briefcase.gd"),
	"bags": preload("res://scripts/game/encounters/bags.gd"),
	"cart": preload("res://scripts/game/encounters/cart.gd"),
}

var g: Node
var p: Player
var scene: StreetScene = null
var wait: float = DATA.FIRST
## Les dernières scènes vues, et combien de fois on a aidé (sauvegardé).
var recent: Array = []
var good := {}
var rng := RandomNumberGenerator.new()
## Essais : rien n'arrive tout seul.
var asleep := false
var _meshes := {}
var _try := 0.0
var _next_car := 0


func _init(game: Node) -> void:
	g = game
	p = game.player
	rng.randomize()


# ————————————————————————— Choisir —————————————————————————

## Le moment s'y prête : personne aux trousses, rien d'autre en cours.
func quiet() -> bool:
	return p.alive and g._busted < 0 and g.strangers.tale == null and not g.races.busy() and g.police.stars == 0 and g.jobs.active.is_empty() and g.missions.active.is_empty() and g.robbery.active.is_empty() \
		and not p.riding and g._interior == null and not g.harbor_side.busy() and not g.swim_side.wet() and p.carrying == "" and g._threats.is_empty() and not (p.driven is Boat)


func physics(delta: float) -> void:
	if scene:
		_run(delta)
		return
	if asleep:
		return
	if not quiet():
		wait = maxf(wait, 12.0)
		return
	wait -= delta
	if wait > 0.0:
		return
	_try -= delta
	if _try <= 0.0:
		_try = 1.5
		for id in _draw():
			if start(id):
				return


## Les scènes possibles maintenant, dans un ordre tiré au sort (les plus rares ensuite).
func _draw() -> Array:
	var driving := p.vehicle != null
	var rural: bool = g.world.is_rural(p.pos2)
	var pool := []
	for id: String in DATA.LIST:
		var d: Dictionary = DATA.LIST[id]
		if recent.has(id) or not d["drive" if driving else "foot"] or not g.clock.is_open(d.hours):
			continue
		if rural and not d.get("rural", false):
			continue
		if g.weather.rain > 0.3 and id in ["snapshot", "spill"]:
			continue
		pool.append([rng.randf() / float(d.weight), id])
	pool.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return pool.slice(0, 4).map(func(e: Array) -> String: return e[1])


## Monte la scène. at : où (INF : cherché tout seul). Vrai si elle a pu s'installer.
func start(id: String, at := Vector2.INF) -> bool:
	if scene:
		stop()
	var def: Dictionary = DATA.LIST[id]
	var spot := {"at": at, "dir": Vector2.RIGHT}
	if at == Vector2.INF:
		spot = StreetSpots.find(g, def, rng)
		if spot.is_empty():
			return false
	else:
		spot = StreetSpots.around(g, def, at, rng)
	var s: StreetScene = SCENES[id].new()
	s.side = self
	s.g = g
	s.p = p
	s.id = id
	s.def = def
	s.at = spot.at
	s.rng.seed = rng.randi()
	s.set_meta("spot", spot)
	scene = s
	if not s.setup():
		stop()
		return false
	recent.append(id)
	if recent.size() > DATA.MEMORY:
		recent.pop_front()
	return true


func _run(delta: float) -> void:
	var s := scene
	s.t += delta
	s.pt += delta
	s.people.assign(s.people.filter(func(n) -> bool: return is_instance_valid(n)))
	for n in s.people:
		s.hold(n)
	g.npcs.stage = s.mark() if s.phase != "over" else Vector2.INF
	if s.phase == "over":
		s.after(delta)
	else:
		s.update(delta)
	if scene != s:
		return
	for n in s.people:
		s.aside(n, delta)
	var d := s.mark().distance_to(p.pos2)
	var far: float = DATA.LOST_ENGAGED if s.engaged and not s.over else DATA.LOST
	if s.over and s.pt > 5.0 and not _on_screen(s) or d > far or not p.alive or g._busted >= 0 or (not s.engaged and s.t > DATA.PATIENCE and not _on_screen(s)):
		stop()


func _on_screen(s: StreetScene) -> bool:
	for n in s.people:
		if is_instance_valid(n) and ViewFrame.shows(n.pos2):
			return true
	for v in s.cars:
		if is_instance_valid(v) and v != p.vehicle and ViewFrame.shows(v.pos2):
			return true
	return ViewFrame.shows(s.at) and not s.things.is_empty()


## Range la scène : les gens redeviennent des passants, les voitures restent là, les objets disparaissent.
func stop() -> void:
	var s := scene
	scene = null
	if s == null:
		return
	g.npcs.stage = Vector2.INF
	s.gone()
	for n in s.people.duplicate():
		if is_instance_valid(n):
			if ViewFrame.shows(n.pos2) and n.alive:
				s.release(n)
			elif n.alive:
				g.npcs.remove(n)
	for v in s.cars:
		if is_instance_valid(v):
			v.passenger = {}
			if v == p.vehicle or ViewFrame.shows(v.pos2):
				v.driver = {} if v == p.vehicle else v.driver
				v.ai_controls = {}
				v.kind = "extra"
			else:
				g._remove_vehicle(v)
	for o in s.things:
		if is_instance_valid(o):
			o.queue_free()
	p.model.hands().work = ""
	wait = rng.randf_range(DATA.EVERY[0], DATA.EVERY[1])
	_try = 0.0


# ————————————————————————— Branché sur le jeu —————————————————————————

func context() -> Array:
	return scene.context() if scene and not scene.over else []


func action() -> bool:
	if context().is_empty():
		return false
	scene.engaged = true
	scene.action()
	return true


func strike(from: Vector2, facing: float) -> void:
	if scene:
		scene.strike(from, facing)


func status() -> String:
	return scene.status() if scene and not scene.over else ""


func draw(delta: float) -> void:
	if scene:
		scene.draw(delta)


func target() -> Vector2:
	return scene.goal if scene and scene.engaged and not scene.over else Vector2.INF


## Le « ? » de la mini-carte et au-dessus de la tête : une rencontre qui attend.
func mark() -> Vector2:
	return scene.mark() if scene and not scene.engaged and not scene.over else Vector2.INF


func reset() -> void:
	stop()


func helped(id: String) -> void:
	good[id] = int(good.get(id, 0)) + 1
	g._save()


# ————————————————————————— Outils des scènes —————————————————————————

func mesh(model: String, paint := {}) -> Mesh:
	var key := model + str(paint)
	if not _meshes.has(key):
		var kit := MeshKit.new()
		PlantKit.place_xf(kit, model, Transform3D(), 1.0, paint)
		_meshes[key] = kit.build()
	return _meshes[key]


func car(style: String, color: String, at: Vector2, heading: float, label := "") -> Vehicle:
	_next_car += 1
	var spec: Dictionary = preload("res://data/vehicles.gd").spec(style)
	return g._add_vehicle({"id": "sc%d" % _next_car, "kind": "scene", "style": style, "color": color, "name": label if label != "" else String(spec.label),
		"x": at.x, "y": at.y, "heading": rad_to_deg(heading)})


## Libère les places de stationnement autour de at (appelé hors de la vue du joueur, quand la scène s'installe).
func clear_bays(at: Vector2, reach: float) -> void:
	for i: int in g.parked.near(at, reach):
		if g.parked.cars.has(i):
			var v: Vehicle = g.parked.cars[i]
			if is_instance_valid(v):
				if ViewFrame.shows(v.pos2):
					continue
				g.parked.cars.erase(i)
				g._remove_vehicle(v)
		g.parked.emptied[i] = true


## De l'argent gagné dans la rue : compté, annoncé, avec une paillette.
func pay(amount: int, clean: bool, at: Vector2) -> void:
	if amount <= 0:
		return
	if clean:
		p.money += amount
	else:
		p.dirty += amount
	g.effects.twinkle(at, g._ground_at(at))
	g.sound.play("buy", -10.0)
	g.hud.toast("+%d €%s" % [amount, "" if clean else " (argent sale)"], 2.2)
