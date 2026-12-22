class_name Birds
extends RefCounted
## Pigeons sur les places et goélands près de l'eau : ils picorent, s'envolent quand on approche
## (à pied, en voiture, un coup de feu), tournent un moment puis reviennent se poser.
## Seulement du décor vivant : rien à percuter. L'affichage est dans render/birds_view.gd.

## Objets autour desquels les oiseaux se posent, par espèce : type d'objet → oiseaux.
const PERCHES := {
	"pigeon": {"fountain": 14, "newsstand": 5, "stall": 2, "cafe_table": 1, "bench": 2},
	"gull": {"bollard": 1, "boat": 2, "lighthouse": 6, "parasol": 2, "crates": 2, "lifeguard": 3},
}
const NEAR := 75.0
const FAR := 100.0
const MAX_BIRDS := 70
const FEAR := 3.6
const CAR_FEAR := 8.0

var world: ZoneWorld
## Lieux où se posent les oiseaux : [{pos, kind, count, r}].
var spots: Array[Dictionary] = []
## Oiseaux vivants : {kind, home, pos (Vector2), h, facing, state: "peck"|"fly"|"land", t, angle, phase, spot}.
var birds: Array[Dictionary] = []
var _active := {}
var _rng := RandomNumberGenerator.new()
var _t := 0.0


func _init(w: ZoneWorld) -> void:
	world = w
	_rng.seed = 77
	for p: Dictionary in w.zone.props:
		for kind: String in PERCHES:
			if PERCHES[kind].has(p.type) and not p.get("court", false):
				var r := 3.0 if p.type != "fountain" else float(p.get("size", 3.0)) + 3.5
				spots.append({"pos": Vector2(p.x, p.y), "kind": kind, "count": int(PERCHES[kind][p.type]), "r": r})


## Un point libre pour se poser autour d'un lieu, INF s'il n'y en a pas.
func _landing(s: Dictionary) -> Vector2:
	for k in 8:
		var p: Vector2 = s.pos + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.9, s.r)
		if not world.blocked(p, 0.15) and world.surface_at(p) != "asphalt":
			return p
	return Vector2.INF


func scare(at: Vector2, radius: float) -> void:
	for b in birds:
		if b.state != "fly" and (b.pos as Vector2).distance_to(at) < radius:
			_take_off(b, at)


func _take_off(b: Dictionary, from: Vector2) -> void:
	b.state = "fly"
	b.t = _rng.randf_range(7.0, 13.0)
	b.angle = ((b.pos as Vector2) - from).angle() + _rng.randf_range(-0.6, 0.6)
	b.turn = _rng.randf_range(0.35, 0.7) * (1.0 if _rng.randf() < 0.5 else -1.0)
	b.top = _rng.randf_range(6.0, 11.0)


## presence : on est en plein jour et il ne pleut pas trop.
func update(delta: float, focus: Vector2, vehicles: Array, presence: bool) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.7
		_refresh(focus, presence)
	for b in birds:
		b.phase += delta
		match b.state:
			"peck":
				if (b.pos as Vector2).distance_to(focus) < FEAR:
					_take_off(b, focus)
					continue
				for v: Vehicle in vehicles:
					if absf(v.speed) > 2.0 and v.pos2.distance_to(b.pos) < CAR_FEAR:
						_take_off(b, v.pos2)
						break
				b.t -= delta
				if b.t <= 0.0:
					# Quelques petits pas, puis il recommence à picorer.
					b.t = _rng.randf_range(1.0, 4.0)
					b.facing += _rng.randf_range(-1.4, 1.4)
					var step: Vector2 = b.pos + Vector2.from_angle(b.facing) * 0.35
					if step.distance_to(b.home) < 1.6 and not world.blocked(step, 0.12):
						b.goal = step
				b.pos = (b.pos as Vector2).move_toward(b.goal, delta * 0.5)
			"fly":
				b.t -= delta
				b.angle += b.turn * delta
				b.facing = b.angle
				b.pos += Vector2.from_angle(b.angle) * 7.5 * delta
				b.h = move_toward(b.h, b.top, delta * 3.6)
				if b.t <= 0.0:
					b.state = "land"
			"land":
				var to: Vector2 = b.home - b.pos
				if to.length() < 0.25:
					b.h = maxf(0.0, b.h - delta * 3.0)
					if b.h <= 0.0:
						b.state = "peck"
						b.goal = b.pos
						b.t = 1.0
				else:
					b.facing = to.angle()
					b.pos += to.normalized() * minf(to.length(), 6.5 * delta)
					b.h = move_toward(b.h, minf(b.h, to.length() * 0.55), delta * 5.0)


func _refresh(focus: Vector2, presence: bool) -> void:
	birds = birds.filter(func(b: Dictionary) -> bool:
		var keep: bool = (b.pos as Vector2).distance_to(focus) < FAR and (presence or b.state == "peck" and (b.pos as Vector2).distance_to(focus) < 30.0)
		if not keep:
			_active.erase(b.spot)
		return keep)
	if not presence:
		return
	for i in spots.size():
		if birds.size() >= MAX_BIRDS:
			return
		var s: Dictionary = spots[i]
		if _active.has(i) or (s.pos as Vector2).distance_to(focus) > NEAR:
			continue
		_active[i] = true
		for k in int(s.count):
			var p := _landing(s)
			if p != Vector2.INF and p.distance_to(focus) > FEAR:
				birds.append({"kind": s.kind, "home": p, "goal": p, "pos": p, "h": 0.0, "facing": _rng.randf() * TAU, "state": "peck",
					"t": _rng.randf() * 3.0, "angle": 0.0, "turn": 0.5, "top": 8.0, "phase": _rng.randf() * 10.0, "spot": i})
