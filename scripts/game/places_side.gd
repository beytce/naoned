class_name PlacesSide
extends RefCounted
## LES GRANDS LIEUX (étape 41, lot E) : le Grand Hôtel et son casino, la boîte de nuit, la station-service, la gare, le
## circuit, les calanques. Un objet par lieu dans scripts/game/places/ ; ici, on les appelle à tour de rôle.

var g: Node
var p: Player
var palace: Palace
var club: Nightclub
var fuel: FuelStop
var rail: Railway
var track: Circuit
var coves: Coves
var cave: SmugglerCave
var list: Array = []
var _hooked := false


func _init(game: Node) -> void:
	g = game
	p = game.player
	palace = Palace.new(self)
	club = Nightclub.new(self)
	fuel = FuelStop.new(self)
	rail = Railway.new(self)
	track = Circuit.new(self)
	coves = Coves.new(self)
	cave = SmugglerCave.new(self)
	list = [palace, club, fuel, rail, track, coves, cave]


func mesh(model: String, paint := {}) -> Mesh:
	return g.streets.mesh(model, paint)


func pay(amount: int, clean: bool, at: Vector2) -> void:
	g.streets.pay(amount, clean, at)


func physics(delta: float) -> void:
	if not _hooked:
		_hooked = true
		for x: GrandPlace in list:
			x.hook()
		g.police.lawless = func(at: Vector2) -> bool: return cave.live and g.world.halls.hall(at).get("id", "") == "grotte"
	for x: GrandPlace in list:
		x.t += delta
		x.physics(delta)


func draw(delta: float) -> void:
	for x: GrandPlace in list:
		x.draw(delta)


func context() -> Array:
	for x: GrandPlace in list:
		var c := x.context()
		if not c.is_empty():
			return c
	return []


func action() -> bool:
	for x: GrandPlace in list:
		if not x.context().is_empty():
			x.action()
			return true
	return false


## Le joueur est à une table : ses boutons sont pour le jeu.
func playing() -> Object:
	for x: GrandPlace in list:
		if x.playing():
			return x.playing()
	return null


## La vue s'en va regarder ailleurs, à pied (tribune, plongeoir, banc du belvédère) ; INF : non.
func outlook() -> Vector2:
	for x: GrandPlace in [track, coves]:
		if x.outlook() != Vector2.INF:
			return x.outlook()
	return Vector2.INF


func outlook_far() -> float:
	return track.outlook_far() if track.outlook() != Vector2.INF else coves.outlook_far()


func touch() -> HeistTouch:
	return cave.hand


func skip(seconds: float) -> void:
	for x: GrandPlace in list:
		x.skip(seconds)


## Où regarder pendant ce temps (Vector2.INF : rien de spécial).
func focus() -> Vector2:
	if palace.play:
		return palace.play.rig.c
	if not rail.scope.is_empty():
		return rail.scope.look
	return p.pos2 if club.dance else Vector2.INF


func status() -> String:
	for x: GrandPlace in list:
		if x.status() != "":
			return x.status()
	return ""


## Ce que font ses mains : [geste, où] ou [].
func hands() -> Array:
	for x: GrandPlace in list:
		if x.pose != "":
			return [x.pose, x.pose_at]
	return []


func speakers() -> Dictionary:
	return {"concierge": {"name": Palace.CASINO.CONCIERGE_NAME, "look": Palace.CASINO.CONCIERGE}}


## Leurs signes sur la carte : [où, dessin].
func sights() -> Array:
	var out := []
	for x: GrandPlace in list:
		out.append_array(x.sights())
	return out


## Une balle passe, une explosion souffle : les pompes de la station n'aiment ni l'une ni l'autre.
func strike(traces: Array) -> void:
	fuel.bullets(traces)
	rail.bullets(traces)


func blast(at: Vector2, radius: float, by_player: bool) -> void:
	fuel.blast(at, radius, by_player)
	rail.blast(at, radius, by_player)


func reset() -> void:
	for x: GrandPlace in list:
		x.reset()


func to_save() -> Dictionary:
	var out := {}
	for x: GrandPlace in list:
		out[x.id] = x.to_save()
	return out


func from_save(d: Dictionary) -> void:
	for x: GrandPlace in list:
		x.from_save(d.get(x.id, {}))


## Commandes d'essai : « place grand_hotel [slot|roulette|cards|desk|bed|bar|cage] ».
func trial(id: String, spot: String) -> void:
	for x: GrandPlace in list:
		if x.id == id and x.has_method("trial"):
			x.trial(spot)
