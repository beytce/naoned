extends StreetScene
## Une vieille dame et ses deux cabas. On les porte jusqu'à sa porte, à son pas, en écoutant ses histoires.

var lady: Npc
var _home := Vector2.INF
var _chat := 5.0



func setup() -> bool:
	_home = _door()
	if _home == Vector2.INF:
		return false
	lady = actor(at, look("f", "old"), "Vieille dame")
	hold_in(lady.model, "m_shopping_0")
	go("tired")
	return true


## Au pied d'une maison du quartier, à une petite marche.
func _door() -> Vector2:
	var best := Vector2.INF
	for id: String in g.world.nodes:
		var q: Vector2 = g.world.nodes[id].pos
		var d := q.distance_to(at)
		if d > 34.0 and d < 62.0 and not g.world.is_rural(q) and g.world.surface_at(q) != "asphalt" and g.world.interior_at(q) == null and rng.randf() < 0.25:
			best = q
	return best


func update(delta: float) -> void:
	if not calm(lady):
		hold_in(p.model, "")
		finish(false)
		return
	match phase:
		"tired":
			var d := lady.pos2.distance_to(p.pos2)
			if d < 9.0:
				still(lady, delta)
				face(lady, p.pos2, delta)
				lady.model.hands().work = "hail" if d > 4.0 else ""
				if fmod(t, 8.0) < delta:
					say(lady, line("bags", "call"), 3.8, false)
			else:
				lady.model.hands().work = "loaded"
				travel(lady, _home, 0.75, delta)
		"walk":
			goal = _home
			p.model.hands().work = "loaded" if p.vehicle == null and p.weapon == "fists" else ""
			var d := lady.pos2.distance_to(p.pos2)
			# Elle va à son pas, vers chez elle ; elle s'arrête si on la distance.
			if d < 11.0:
				travel(lady, _home, 1.9, delta, 1.3)
			else:
				still(lady, delta)
				face(lady, p.pos2, delta)
			_chat -= delta
			if _chat < 0.0:
				_chat = 9.0
				say(lady, line("bags", "chat"), 4.2)
			if d > 42.0:
				say(lady, line("bags", "kept"), 3.0)
				g.hud.toast("Tu as posé les cabas au coin de la rue.", 2.5)
				hold_in(p.model, "")
				finish(false)
			elif lady.pos2.distance_to(_home) < 2.0 and d < 3.5:
				p.model.hands().work = ""
				hold_in(p.model, "")
				hold_in(lady.model, "m_shopping_0")
				reward(lady, DATA.PAY.bags, line("bags", "thanks"))
				p.health = minf(100.0, p.health + 40.0)
				finish(true)


func context() -> Array:
	return ["Aider", "Porter ses cabas"] if phase == "tired" and near(lady, 2.2) and free_hands() else []


func action() -> void:
	lady.model.hands().work = ""
	g.gestures.talk(lady)
	lady.model.hands().begin("give", Vector3.INF, func() -> void:
		hold_in(lady.model, "")
		hold_in(p.model, "m_shopping_0")
		g.sound.play("draw_cloth", -12.0))
	p.model.hands().begin("receive")
	say(lady, "Oh, vous êtes bien aimable. C'est tout droit, puis à gauche.", 3.5, false)
	go("walk")


func status() -> String:
	return "Accompagne la vieille dame jusqu'à sa porte" if phase == "walk" else ""


func gone() -> void:
	p.model.hands().work = ""
	hold_in(p.model, "")
	if is_instance_valid(lady):
		hold_in(lady.model, "")
