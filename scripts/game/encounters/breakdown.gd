extends StreetScene
## Une voiture en panne, le capot ouvert, qui fume. On met les mains dans le moteur ; si rien n'y fait, on la pousse
## jusqu'à une place libre, un peu plus loin.

const REPAIR := 4.2

var owner_: Npc
var car: Vehicle
var _lucky := false
var _work := 0.0
var _bay := Vector2.INF
var _dir := Vector2.RIGHT
var _smoke := 0.0
var _pushing := false
var _rolling := 0.0


func setup() -> bool:
	var spot: Dictionary = get_meta("spot")
	_dir = spot.dir
	at = at + spot.right * (float(spot.half) - 1.15)
	side.clear_bays(at, 9.0)
	side.clear_bays(at + _dir * 12.0, 8.0)
	var style: String = ["berline", "citadine", "garrigue", "puce", "cigale"][rng.randi() % 5]
	car = side.car(style, ["#c9c4b4", "#7c8a96", "#8a4a3c", "#4e6a58"][rng.randi() % 4], at, _dir.angle(), "la voiture en panne")
	car.occupied = false
	car.health = 34.0
	car.hood = 1.0
	cars.append(car)
	_lucky = rng.randf() < 0.55
	_bay = at + _dir * 12.0
	owner_ = actor(_nose(), look(), "Automobiliste", (-_dir).angle())
	go("stuck")
	return true


## Debout devant le capot, de trois quarts.
func _nose() -> Vector2:
	return car.pos2 + car.forward * (float(car.spec.length) / 2.0 + 0.5)


func mark() -> Vector2:
	return owner_.pos2 if is_instance_valid(owner_) else at


func update(delta: float) -> void:
	if not is_instance_valid(car) or car.burnt or not calm(owner_) or car == p.vehicle:
		finish(false)
		return
	_smoke -= delta
	if _smoke < 0.0 and phase in ["stuck", "mending", "tried"] and ViewFrame.shows(car.pos2):
		_smoke = 0.55
		g.effects.smoke_puff(car.pos2 + car.forward * (float(car.spec.length) / 2.0 - 0.7), g._ground_at(car.pos2) + 0.9, 0.7)
	match phase:
		"stuck":
			var d := owner_.pos2.distance_to(p.pos2 if p.vehicle == null else p.vehicle.pos2)
			if d < 11.0:
				owner_.model.hands().work = "hail" if d > 4.0 else ""
				still(owner_, delta)
				face(owner_, p.pos2, delta)
				if fmod(t, 8.0) < delta:
					say(owner_, line("breakdown", "call" if fmod(t, 16.0) < 8.0 else "try"), 3.5, false)
			else:
				owner_.model.hands().work = "mend"
				if step(owner_, _nose(), 1.6, delta, 0.25):
					face(owner_, car.pos2, delta)
				if fmod(t, 9.0) < delta:
					owner_.model.hands().begin("kick")
		"mending":
			_step_aside(delta)
			if p.pos2.distance_to(_nose()) > 1.3 or p.vehicle or p.stun_time > 0.0 or Controls.move().length() > 0.4 and pt > 0.4:
				p.model.hands().work = ""
				go("stuck")
				return
			p.facing = rotate_toward(p.facing, (car.pos2 - p.pos2).angle(), 9.0 * delta)
			p.model.hands().work = "mend"
			_work += delta
			if fmod(_work, 0.8) < delta:
				g.sound.play("reload_in" if rng.randf() < 0.5 else "port_clank", -20.0, 0.2)
			if _work >= REPAIR:
				p.model.hands().work = ""
				if _lucky:
					_fixed()
				else:
					say(owner_, line("breakdown", "push"), 4.5)
					g.hud.toast("Mets-toi derrière la voiture et pousse.", 3.0)
					car.hood = 0.0
					go("push")
		"push":
			_push(delta)
		"off":
			# Il remonte à bord, on ne le reverra pas.
			still(owner_, delta)


func _step_aside(delta: float) -> void:
	if step(owner_, _nose() + car.right_side() * 1.3, 2.0, delta, 0.3):
		face(owner_, car.pos2 + car.forward, delta)


## La voiture avance tant que le joueur pousse derrière, dans l'axe.
func _push(delta: float) -> void:
	goal = _bay
	var tail := car.pos2 - car.forward * (float(car.spec.length) / 2.0 + 0.42)
	var in_place := p.vehicle == null and p.alive and p.pos2.distance_to(tail) < 0.8
	var want := Controls.move()
	var way: Vector2 = g.camera.to_map(want) if want.length() > 0.2 else Vector2.ZERO
	_pushing = in_place and way.dot(car.forward) > 0.3
	# Lui, il tient le volant par la portière et marche à côté.
	var door := Gestures.stand(car, 0)
	step(owner_, door, 3.0, delta, 0.25)
	if owner_.pos2.distance_to(door) < 0.6:
		owner_.facing = rotate_toward(owner_.facing, car.heading, 8.0 * delta)
		owner_.model.hands().work = "push" if _pushing else ""
	if _pushing:
		_rolling = move_toward(_rolling, 1.55, 1.3 * delta)
		p.facing = rotate_toward(p.facing, car.heading, 9.0 * delta)
		p.model.hands().work = "push"
	else:
		_rolling = move_toward(_rolling, 0.0, 1.6 * delta)
		p.model.hands().work = ""
	if _rolling > 0.0:
		# (Sans conducteur, le jeu la tient à l'arrêt : c'est ici qu'elle roule.)
		var before := car.pos2
		car.speed = _rolling
		car.velocity = Vector3(car.forward.x, 0, car.forward.y) * _rolling
		car.move_and_slide()
		car.position.y = 0.0
		if _pushing:
			p.pos2 += car.pos2 - before
			p.vel2 = car.forward * _rolling
	if (car.pos2 - _bay).dot(_dir) > -0.6:
		car.speed = 0.0
		p.model.hands().work = ""
		say(owner_, line("breakdown", "pushed"), 4.0)
		_thank(DATA.PAY.push, line("breakdown", "pushed"))


func _fixed() -> void:
	car.hood = 0.0
	car.health = 70.0
	g.sound.play("boot_close", -8.0)
	g.effects.exhaust(car.model.tail()[0], car.model.tail()[1], true)
	_thank(DATA.PAY.breakdown, line("breakdown", "fixed"))


func _thank(amount: int, text: String) -> void:
	owner_.model.hands().work = ""
	reward(owner_, amount, text)
	finish(true)


func context() -> Array:
	if phase == "stuck" and free_hands() and p.pos2.distance_to(_nose()) < 1.9:
		return ["Réparer", "Regarder le moteur"]
	return []


func action() -> void:
	# Il laisse la place : on se met devant le capot.
	go("mending")


func status() -> String:
	match phase:
		"mending": return "Tu bricoles le moteur… %d %%" % int(100.0 * minf(1.0, _work / REPAIR))
		"push": return "Pousse la voiture jusqu'à la place libre"
	return ""


func gone() -> void:
	p.model.hands().work = ""
	if is_instance_valid(car):
		car.hood = 0.0
