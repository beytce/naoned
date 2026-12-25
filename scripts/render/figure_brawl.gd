class_name FigureBrawl
extends RefCounted
## La bagarre à mains nues d'une figurine (retour du porteur : « revoir les animations de bagarre à mains nues ») : une
## vraie garde, poings levés, qui sautille un peu et reste un moment après un coup ; sept coups différents (directs,
## crochet, au ventre, uppercut, grand coup, coup de pied) où tout le corps frappe, pieds au sol. FigureActs l'avance et
## décide quand un coup part ; les poses sont dans data/brawl.gd. Affichage seulement.

const DATA := preload("res://data/brawl.gd")
const FORM := ["yaw", "lean", "tilt", "at", "chin", "look", "l", "pl", "r", "pr", "fl", "fr", "leg", "up"]

var m: CharacterModel
## Garde demandée : combien de temps encore (s).
var ready := 0.0
## L'adversaire du joueur annonce son coup : il l'arme (0 ou 1).
var load := 0.0
## Le coup en cours, et le suivant s'il est déjà armé.
var move := ""
var next := ""

var _on := 0.0
var _tell := 0.0
var _now := {}
var _from := {}
var _keys := {}
var _hand := -1.0
## Le dernier coup de chaque main.
var _last := {}
var _beat := randf() * 6.0
## Jusqu'où vont le poing (visage, ventre) et la semelle (unités, devant lui) ; de combien il doit reculer la tête.
var _far := {"face": 0.62, "belly": 0.7}
var _room := 1.0


func _init(model: CharacterModel) -> void:
	m = model


func quiet() -> bool:
	return _on <= 0.0 and ready <= 0.0 and load <= 0.0 and move == ""


## En garde, ou en train de frapper (0 … 1) : les autres gestes attendent.
func up() -> float:
	return _on


## Un coup. Renvoie son nom. away : distance de celui qu'il touche (m).
func strike(heavy: bool, away: float) -> String:
	if _tell > 0.55 and next != "":
		move = next
	else:
		move = _choose(heavy)
	next = ""
	_hand = 1.0 if move in DATA.RIGHT or move in DATA.HEAVY else -1.0
	_from = _now.duplicate() if not _now.is_empty() else {}
	ready = maxf(ready, DATA.KEEP)
	var gap := maxf(away, DATA.SPACE - 0.1) if away < 9.0 else INF
	_far.face = clampf((gap - 0.71) / CharacterModel.SCALE + 0.02, 0.5, 0.74)
	_far.belly = clampf((gap - FigureActs.CHEST) / CharacterModel.SCALE, 0.5, 0.76)
	_room = clampf((away - FigureActs.HEADS) / CharacterModel.SCALE, -0.2, 1.0) if away < 9.0 else 1.0
	_keys = {}
	for part: String in ["wind", "hit", "end"]:
		_keys[part] = _pose(DATA.MOVES[move][part])
	return move


## Il a annoncé le coup : l'armé est déjà fait.
func announced() -> bool:
	return _tell > 0.55


func _choose(heavy: bool) -> String:
	var list: Array = DATA.HEAVY if heavy else DATA.LEFT if _hand > 0.0 else DATA.RIGHT
	var hand := "heavy" if heavy else "left" if _hand > 0.0 else "right"
	var pick: String = list[randi() % list.size()]
	if pick == _last.get(hand, ""):
		# (Jamais deux fois de suite le même coup de la même main.)
		pick = list[(list.find(pick) + 1) % list.size()]
	_last[hand] = pick
	return pick


func _pose(over: Dictionary) -> Dictionary:
	var out := DATA.GUARD.duplicate()
	var far: float = _far.belly if move in ["body", "kick"] else _far.face
	for key: String in over:
		var v: Variant = over[key]
		if key.begins_with("aim_"):
			out[key.substr(4)] = Vector3((v as Vector3).x * far, (v as Vector3).y, (v as Vector3).z)
		else:
			out[key] = v
	return out


static func _mix(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var out := {}
	for key: String in FORM:
		out[key] = lerp(a[key], b[key], k)
	return out


## La garde en ce moment : il ne reste jamais figé.
func _guard() -> Dictionary:
	var g := DATA.GUARD.duplicate()
	var a := sin(_beat * TAU)
	var b := sin(_beat * PI + 0.7)
	g.at += Vector3(b * 0.014, a * DATA.BOB_UP, b * 0.012)
	g.tilt += b * 0.035
	g.yaw += b * 0.05
	g.l += Vector3(a * 0.012, b * 0.014, 0)
	g.r += Vector3(-a * 0.01, -b * 0.012, 0)
	return g


## t : temps depuis l'appui ; times : [armer, frapper, tenir, revenir] (data/gestures.gd).
func step(delta: float, t: float, times: Array) -> void:
	var can := m.weapon == "fists" and m.pose == "" and m.roll <= 0.0 and m.swim <= 0.01 and m.sit <= 0.01 and not m.driving and not m.riding \
		and not m.scooting and m.astride.is_empty() and not (m.life and m.life.lying > 0.0) and m.pivot.rotation.z < 0.3 and not m._hands_up
	ready = maxf(0.0, ready - delta)
	if times.is_empty():
		move = ""
	var want := can and (ready > 0.0 or load > 0.0 or move != "")
	_on = move_toward(_on, 1.0 if want else 0.0, delta / (0.05 if move != "" else DATA.RAISE if want else 0.08 if not can else DATA.DROP))
	_tell = move_toward(_tell, load if move == "" else 0.0, delta / (0.17 if move == "" else 0.05))
	if _on <= 0.0:
		_now = {}
		return
	_beat += delta * DATA.BOB
	var guard := _guard()
	if move == "":
		if load > 0.0 and next == "":
			next = _choose(randf() < 0.2)
			_keys = {"wind": _pose(DATA.MOVES[next].wind)}
		_now = _mix(guard, _keys.wind, smoothstep(0.0, 1.0, _tell)) if _tell > 0.0 and _keys.has("wind") else guard
	else:
		if _from.is_empty():
			_from = guard
		var a: float = times[0]
		var b: float = a + times[1]
		var c: float = b + times[2]
		if t < a:
			var u := t / a
			_now = _mix(_from, _keys.wind, 1.0 - (1.0 - u) * (1.0 - u))
		elif t < b:
			_now = _mix(_keys.wind, _keys.hit, pow((t - a) / (b - a), 1.35))
		elif t < c:
			var u := minf(1.0, (t - b) / (times[2] * 0.7))
			_now = _mix(_keys.hit, _keys.end, 1.0 - (1.0 - u) * (1.0 - u))
		else:
			_now = _mix(_keys.end, guard, smoothstep(c, c + float(times[3]), t))
	_show(smoothstep(0.0, 1.0, _on))


func _show(k: float) -> void:
	var a := m.acts
	var q := _now
	var strong := move != ""
	var going := clampf(m._pace / 2.5, 0.0, 1.0)
	# En marchant, le corps garde sa démarche ; les poings restent hauts.
	var trunk := k * (1.0 - (0.35 if strong else 0.65) * going)
	m.body.rotation = Vector3(lerpf(m.body.rotation.x, q.tilt, trunk), lerpf(m.body.rotation.y, q.yaw, trunk), lerpf(m.body.rotation.z, q.lean, trunk))
	var at: Vector3 = q.at
	at.x = minf(at.x, maxf(_room, -0.15)) if strong else at.x
	m.body.position += at * trunk
	m.head.rotation = Vector3(lerpf(m.head.rotation.x, -float(q.tilt) * 0.6, trunk), lerpf(m.head.rotation.y, -float(q.yaw) * 0.9 + float(q.look), trunk),
		lerpf(m.head.rotation.z, float(q.chin) - float(q.lean) * 0.75, trunk))
	for right: bool in [false, true]:
		var to := a._front(q.r.x if right else q.l.x, q.r.y if right else q.l.y, q.r.z if right else q.l.z)
		var arm := m.arm_r if right else m.arm_l
		var far := (to - arm.position).length() / (CharacterModel.UPPER + CharacterModel.FORE - 0.004)
		arm.scale = Vector3.ONE * lerpf(1.0, clampf(far, 1.0, DATA.STRETCH), k)
		a.reach(right, to, k, q.pr if right else q.pl)
	a._punched = true
	var feet := m.feet
	if feet == null or going > 0.6 or m.airborne:
		return
	feet.stance = [q.fl, q.fr] as Array[Vector3]
	feet.quick = true
	if float(q.up) > 0.0:
		feet.lifted[1] = true
		var u := smoothstep(0.0, 0.6, float(q.up))
		var rest := m.leg_r.transform * m.shin_r.transform * FigureFeet.SOLE
		var to: Vector3 = rest.lerp(a._front(q.leg.x, q.leg.y, q.leg.z), u * k)
		m._limb(m.leg_r, m.shin_r, CharacterModel.THIGH, -FigureFeet.SOLE.y, to, Vector3(0.3, 1.0, 0.25), -1.0)
