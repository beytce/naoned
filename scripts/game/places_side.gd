class_name PlacesSide
extends RefCounted
## LES GRANDS LIEUX (étape 41, lot E) : le Grand Hôtel et son casino, la boîte de nuit, la station-service, la gare, le
## circuit, les calanques. Un objet par lieu dans scripts/game/places/ ; ici, on les appelle à tour de rôle.

var g: Node
var p: Player
var palace: Palace
var list: Array = []
var _hooked := false


func _init(game: Node) -> void:
	g = game
	p = game.player
	palace = Palace.new(self)
	list = [palace]


func mesh(model: String, paint := {}) -> Mesh:
	return g.streets.mesh(model, paint)


func pay(amount: int, clean: bool, at: Vector2) -> void:
	g.streets.pay(amount, clean, at)


func physics(delta: float) -> void:
	if not _hooked:
		_hooked = true
		for x: GrandPlace in list:
			x.hook()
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
func playing() -> TablePlay:
	return palace.play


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
