class_name FigureFeet
extends RefCounted
## Les pieds d'une figurine arrêtée (retour du porteur : « les pieds bougent tout seuls quand il est à l'arrêt »).
## À l'arrêt, chaque semelle reste où elle est posée : le corps respire, se penche, change d'appui ou frappe au-dessus,
## les jambes suivent. Si le corps tourne ou se déplace trop, un pied se lève et fait un vrai pas, puis l'autre ; jamais
## les deux à la fois, jamais de glissade.
## En marche (étape 42, lot 4) : même règle. Un pied posé ne bouge plus, le corps passe au-dessus, l'autre jambe revient
## devant ; quand il court, les deux quittent le sol un instant. La cadence et le haut du corps sont dans CharacterModel,
## dont animate appelle hold tout à la fin. Affichage seulement ; réglages : data/gestures.gd (PLANT, STEP, STRIDE).

const DATA := preload("res://data/gestures.gd")
## Milieu de la semelle, sous la cheville (repère du tibia).
const SOLE := Vector3(0.0, -0.171, 0.0)

var m: CharacterModel
## Posé sur ce qui bouge (pont d'un navire, train) : les pieds suivent le sol au lieu de rester en place.
var carried := false
## Où il veut ses pieds (garde, coup, pas de rattrapage) : [Vector3(x, écart de cap, z) gauche, droit], repère de la
## figurine ; vide : là où la pose les met. quick : pas plus vifs.
var stance: Array[Vector3] = []
var quick := false
## Pied levé exprès par un coup de pied.
var lifted := [false, false]
## Nombre de pas faits sur place (pour les essais et le bruit des semelles).
var steps := 0

var _k := 0.0
var _at := [Vector3.INF, Vector3.INF]
var _yaw := [0.0, 0.0]
## Pas en cours : avancement (−1 : posé), départ.
var _t := [-1.0, -1.0]
var _from := [Vector3.ZERO, Vector3.ZERO]
var _yaw_from := [0.0, 0.0]
var _time := [0.16, 0.16]
## Combien chaque pied est tenu (0 : la pose décide, 1 : planté) : le passage de l'un à l'autre se voit à peine.
var _held := [1.0, 1.0]
var _last := Vector3.INF
var _scaled := false
## Depuis combien de temps il ne s'est ni déplacé ni tourné (s) ; son cap d'avant.
var _rest := 0.0
var _way := INF
## En marche ? Pied posé ou en l'air ; ce qu'il garde de sa pose d'appui en quittant le sol (1 → 0) et cette pose ;
## hauteur de la semelle, celle d'où elle s'est posée, et depuis quand (s).
var walking := false
var _down := [true, true]
var _off := [0.0, 0.0]
var _kept := [[Quaternion.IDENTITY, 0.0, 1.0, 0.0], [Quaternion.IDENTITY, 0.0, 1.0, 0.0]]
var _high := [0.0, 0.0]
var _fell := [0.0, 0.0]
var _since := [0.0, 0.0]
## Demi-appui, en phase (CharacterModel le calcule avec la foulée).
var half := PI * 0.5
## Les gestes en cours décident des jambes (danse, enjambée, coup de pied) : pas de pied planté en marchant.
var busy_legs := false
## Pente du sol sous lui (montée par mètre vers l'est et vers le sud) : un pied devant pose plus haut que l'autre en côte.
var slope := Vector2.ZERO
var _tilt := Vector2.ZERO
## Pas posés depuis le début, et le dernier pied posé (0 gauche, 1 droit) : le bruit des pas et les empreintes les suivent.
var landings := 0
var landed := 0


func _init(model: CharacterModel) -> void:
	m = model


## Un pied est-il en l'air ?
func stepping() -> bool:
	return _t[0] >= 0.0 or _t[1] >= 0.0


## Ce pied est-il levé exprès par le geste en cours (à genoux, coup de pied, pas de danse) ?
func raised(i: int) -> bool:
	return _held[i] < 1.0


## Où est posée cette semelle, dans le monde (INF : elle suit la marche).
func planted(i: int) -> Vector3:
	return _at[i] if _k > 0.99 else Vector3.INF


## Sous le milieu de la chaussure qui vient de se poser (carte).
func print_at() -> Vector2:
	var at: Vector3 = _at[landed]
	return Vector2(at.x, at.z) + Vector2(cos(_yaw[landed]), -sin(_yaw[landed])) * 0.05 * m.size


func let_go() -> void:
	if _k > 0.0 or _scaled:
		_k = 0.0
		_loose()


func _loose() -> void:
	walking = false
	_off = [0.0, 0.0]
	_high = [0.0, 0.0]
	_at = [Vector3.INF, Vector3.INF]
	_t = [-1.0, -1.0]
	_held = [1.0, 1.0]
	_last = Vector3.INF
	if _scaled:
		_scaled = false
		m.leg_l.scale = Vector3.ONE
		m.leg_r.scale = Vector3.ONE


## Tout à la fin de la pose. speed : son vrai déplacement (m/s) ; free : assis, couché, en l'air, à l'eau, au volant.
func hold(delta: float, speed: float, free: bool) -> void:
	if free or not m.is_inside_tree():
		let_go()
		return
	# Repoussé par un coup, il ne marche pas à reculons : ses pieds se rattrapent l'un après l'autre.
	var reels := m.life != null and m.life.reeling() and speed < DATA.PLANT.reel
	var stays: bool = speed < DATA.PLANT.speed or reels or not stance.is_empty() and speed < 2.0
	quick = quick or reels
	# (Sur un navire ou un train en marche, le sol bouge : on garde la pose.)
	var tied: bool = stays or not (carried or busy_legs or lifted[0] or lifted[1])
	_k = move_toward(_k, 1.0 if tied else 0.0, delta / (0.07 if tied else 0.05))
	if _k <= 0.0:
		_loose()
		return
	if not stays:
		if delta > 0.0:
			_walk(delta)
			_remember()
		return
	if walking:
		_halt()
	var world := m.global_transform
	_lean(world)
	var size: float = world.basis.get_scale().x
	var flat := Vector3(world.origin.x, 0, world.origin.z)
	if _last != Vector3.INF:
		var went := flat - _last
		if carried or went.length() > 0.6:
			for i in 2:
				_at[i] += went
				_from[i] += went
	var turned := atan2(-world.basis.x.z, world.basis.x.x)
	var steady: bool = _last != Vector3.INF and (carried or flat.distance_to(_last) < 0.002) and _way != INF and absf(angle_difference(_way, turned)) < 0.004
	_rest = _rest + delta if steady and stance.is_empty() else 0.0
	_way = turned
	# Sans rien toucher, le corps respire, se penche, regarde autour : ses pieds, eux, ne bougent plus.
	var most: float = DATA.PLANT.firm if _rest > DATA.PLANT.rest else 1.0
	_last = flat
	var trunk := m.pivot.transform * m.body.transform
	var legs := [m.leg_l, m.leg_r]
	var shins := [m.shin_l, m.shin_r]
	var want := [Vector3.ZERO, Vector3.ZERO]
	var aim := [0.0, 0.0]
	var up := [0.0, 0.0]
	var off := [0.0, 0.0]
	for i in 2:
		var foot: Transform3D = trunk * (legs[i] as Node3D).transform * (shins[i] as Node3D).transform
		var p := foot * SOLE
		var way := foot.basis.x
		up[i] = p.y
		var yaw := atan2(-way.z, way.x)
		if not stance.is_empty() and not lifted[i]:
			p = Vector3(stance[i].x, 0.0, stance[i].z)
			yaw = stance[i].y
			up[i] = 0.0
		var raised: bool = lifted[i] or stance.is_empty() and (p.y > DATA.PLANT.lifted or foot.basis.y.normalized().y < 0.6)
		_held[i] = move_toward(_held[i], 0.0 if raised else 1.0, delta / (0.05 if quick else 0.14))
		if raised and _held[i] <= 0.0:
			# À genoux, un pied levé exprès : la pose décide.
			_at[i] = Vector3.INF
			_t[i] = -1.0
			continue
		var w := world * Vector3(p.x, 0, p.z)
		want[i] = Vector3(w.x, 0, w.z)
		aim[i] = turned + yaw
		if _at[i] == Vector3.INF:
			_at[i] = want[i]
			_yaw[i] = aim[i]
		if _t[i] < 0.0 and not raised:
			var gap: float = (want[i] - _at[i]).length() / (DATA.PLANT.slack * size)
			off[i] = maxf(gap, absf(angle_difference(_yaw[i], aim[i])) / DATA.PLANT.twist)
	# Un seul pied à la fois : celui qui est le plus mal posé (les deux s'il a laissé le premier loin derrière lui).
	var i_first := 0 if off[0] >= off[1] else 1
	if _t[0] < 0.0 and _t[1] < 0.0 or off[i_first] > DATA.PLANT.far:
		var i := i_first
		if off[i] > most:
			_t[i] = 0.0
			_from[i] = _at[i]
			_yaw_from[i] = _yaw[i]
			var far := clampf((off[i] - 1.0) / 3.0, 0.0, 1.0)
			_time[i] = lerpf(DATA.STEP.slow, DATA.STEP.fast, 1.0 if quick else far)
			steps += 1
	for i in 2:
		if _at[i] == Vector3.INF:
			continue
		var lift := 0.0
		if _t[i] >= 0.0:
			_t[i] += delta / _time[i]
			var u := minf(1.0, _t[i])
			var s := smoothstep(0.0, 1.0, u)
			_at[i] = (_from[i] as Vector3).lerp(want[i], s)
			_yaw[i] = lerp_angle(_yaw_from[i], aim[i], s)
			lift = sin(u * PI) * DATA.STEP.lift + float(_high[i]) * (1.0 - s)
			if _t[i] >= 1.0:
				_t[i] = -1.0
				_high[i] = 0.0
		_put(i, world, trunk, lift)
		if _off[i] > 0.0:
			_ease(i, legs[i], shins[i], delta)
	_scaled = true
	_remember()


## La pose des jambes telle qu'on vient de la montrer.
func _remember() -> void:
	for i in 2:
		var leg: Node3D = m.leg_l if i == 0 else m.leg_r
		_was_leg[i] = Quaternion(leg.basis.orthonormalized())
		_was_shin[i] = (m.shin_l if i == 0 else m.shin_r).rotation.z
		_was_scale[i] = leg.scale.x
		_was_hip[i] = leg.position.y - CharacterModel.HIP.y


## Ce pied est-il derrière l'autre dans le sens où il part ? (C'est lui qui s'avance le premier.) way : direction, repère du monde.
func trails(i: int, way: Vector3) -> bool:
	if _at[0] == Vector3.INF or _at[1] == Vector3.INF:
		return i == 0
	return ((_at[i] as Vector3) - (_at[1 - i] as Vector3)).dot(way) < 0.0


## En marche. La phase (CharacterModel.phase) dit à qui le tour : le pied gauche porte autour de PI, le droit autour de 0.
## En l'air, la jambe suit la pose de marche ; posée, elle va chercher sa semelle, presque droite, et se tasse ou s'étire.
func _walk(delta: float) -> void:
	var world := m.global_transform
	_lean(world)
	var flat := Vector3(world.origin.x, 0, world.origin.z)
	var trunk := m.pivot.transform * m.body.transform
	var S: Dictionary = DATA.STRIDE
	var turned := atan2(-world.basis.x.z, world.basis.x.x)
	var went := flat - _last if _last != Vector3.INF else Vector3.ZERO
	_last = flat
	_way = turned
	_rest = 0.0
	if went.length() > maxf(0.6, m._pace * delta * 2.5):
		# Posé ailleurs d'un coup : ses pieds avec lui.
		for i in 2:
			_at[i] += went
	var starts := not walking
	walking = true
	for i in 2:
		var leg: Node3D = m.leg_l if i == 0 else m.leg_r
		var shin: Node3D = m.shin_l if i == 0 else m.shin_r
		var rel := wrapf(m.phase - (PI if i == 0 else 0.0), -PI, PI)
		if starts:
			_t[i] = -1.0
			_held[i] = 1.0
			_since[i] = 1.0
			# (Vu en pleine marche ou retombé d'un saut : la pose le portera jusqu'à son prochain appui.)
			_down[i] = _at[i] != Vector3.INF
			if _down[i] and absf(rel) > half:
				_leave(i)
		if _down[i]:
			var hip := trunk * leg.position
			var now := world.affine_inverse() * Vector3(_at[i].x, world.origin.y, _at[i].z) - Vector3(hip.x, 0, hip.z)
			if rel > half or Vector2(now.x, now.z).length() > float(S.reach) + float(S.loose) or absf(angle_difference(_yaw[i], turned)) > float(S.twist):
				_leave(i)
		if _down[i]:
			_since[i] += delta
			_high[i] = float(_fell[i]) * (1.0 - smoothstep(0.0, 1.0, _since[i] / float(S.touch)))
			_stand(i, leg, shin, world, trunk)
			continue
		if _off[i] > 0.0:
			_ease(i, leg, shin, delta)
		else:
			leg.scale = Vector3.ONE
		# (Pas de cheville et de grandes chaussures : la hanche remonte ce qu'il faut pour que la pointe ne racle pas.)
		var foot := trunk * leg.transform * shin.transform
		var tip := _lowest(foot)
		var far := wrapf(rel - half, 0.0, TAU) / (TAU - 2.0 * half)
		var under := 0.004 + sin(PI * minf(1.0, far)) * lerpf(S.clear[0], S.clear[1], clampf((m._pace - 1.0) / 4.0, 0.0, 1.0)) - _over(foot * tip)
		if under > 0.0:
			leg.position.y += minf(under, S.tuck)
			foot.origin += trunk.basis.y * minf(under, S.tuck)
		var p := foot * SOLE
		_at[i] = world * Vector3(p.x, 0, p.z)
		_yaw[i] = turned
		_high[i] = maxf(0.0, _over(foot * tip))
		if absf(rel) < half and _off[i] <= 0.3:
			_down[i] = true
			_fell[i] = _high[i]
			_since[i] = 0.0
			landed = i
			landings += 1
			var q := foot * tip
			_at[i] = world * Vector3(q.x - tip.x, 0, q.z)
	_scaled = true


## D'une pose à l'autre sans à-coup : la jambe garde un peu de la dernière qu'on a vue.
func _ease(i: int, leg: Node3D, shin: Node3D, delta: float) -> void:
	_off[i] = maxf(0.0, _off[i] - delta / float(DATA.STRIDE.leave))
	var k := smoothstep(0.0, 1.0, _off[i])
	var kept: Array = _kept[i]
	leg.basis = Basis(Quaternion(leg.basis.orthonormalized()).slerp(kept[0], k)).scaled_local(Vector3.ONE * lerpf(leg.scale.x, kept[2], k))
	leg.position.y = lerpf(leg.position.y, CharacterModel.HIP.y + float(kept[3]), k)
	shin.rotation.z = lerpf(shin.rotation.z, kept[1], k)


## Ce pied quitte le sol : il garde un instant sa pose d'appui.
func _leave(i: int) -> void:
	var leg: Node3D = m.leg_l if i == 0 else m.leg_r
	_down[i] = false
	_off[i] = 1.0
	_kept[i] = [_was_leg[i], _was_shin[i], _was_scale[i], _was_hip[i]]


var _was_leg := [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _was_shin := [0.0, 0.0]
var _was_scale := [1.0, 1.0]
var _was_hip := [0.0, 0.0]


## Jambe d'appui : de la hanche à la semelle plantée, le genou à peine plié. La semelle bascule avec la jambe : elle pose
## sur le talon en arrivant, sur la pointe en partant, et ce point-là ne bouge pas.
func _stand(i: int, leg: Node3D, shin: Node3D, world: Transform3D, trunk: Transform3D) -> void:
	var back := trunk.affine_inverse()
	var flat := world.affine_inverse() * Vector3(_at[i].x, world.origin.y, _at[i].z)
	flat.y = _high[i] + _hop() + _tilt.x * flat.x + _tilt.y * flat.z
	var way := (world.basis.inverse() * Vector3(cos(_yaw[i]), 0, -sin(_yaw[i]))).normalized()
	var toes := (back.basis * way).normalized()
	var full := (CharacterModel.THIGH - SOLE.y) * 0.996
	var hip := leg.position
	var local := flat
	for go in 4:
		var to := back * local
		# Trop près du sol : la hanche remonte ; trop loin : la jambe s'étire un peu.
		var gap := to - hip
		var wide := gap.x * gap.x + gap.z * gap.z
		var rise := clampf(gap.y + sqrt(maxf(0.0, full * full - wide)), 0.0, DATA.STRIDE.tuck)
		leg.position = hip + Vector3(0, rise, 0)
		m._limb(leg, shin, CharacterModel.THIGH, -SOLE.y, to, toes, -1.0)
		var foot := trunk * leg.transform * shin.transform
		var tip := _lowest(foot)
		var on := foot * tip
		var off := flat + way * tip.x - on
		off = Vector3(off.x, _high[i] + _hop() - _over(on), 0.0)
		if go == 3 or off.length() < 0.003:
			break
		local += off


## Hauteur d'un point (repère de la figurine) au-dessus du sol, qui peut être en pente.
func _over(p: Vector3) -> float:
	return p.y - _tilt.x * p.x - _tilt.y * p.z


func _sole_low(foot: Transform3D) -> float:
	return _over(foot * _lowest(foot))


## Le point le plus bas d'une semelle (repère du tibia).
func _lowest(foot: Transform3D) -> Vector3:
	var best: Vector3 = FigureLife.SOLE[0]
	var low := INF
	for p: Vector3 in FigureLife.SOLE:
		var y := _over(foot * p)
		if y < low:
			low = y
			best = p
	return best


## Il sursaute : ses pieds décollent avec lui.
func _hop() -> float:
	return maxf(0.0, m.body.position.y - 0.07)


func _lean(world: Transform3D) -> void:
	var size := world.basis.x.length()
	_tilt = Vector2(slope.x * world.basis.x.x + slope.y * world.basis.x.z, slope.x * world.basis.z.x + slope.y * world.basis.z.z) / size


## Il s'arrête : le pied qui est en l'air se pose sous lui, l'autre le rejoint s'il est resté loin.
func _halt() -> void:
	walking = false
	for i in 2:
		if _down[i]:
			_t[i] = -1.0
			_high[i] = 0.0
			continue
		_t[i] = 0.0
		_from[i] = _at[i]
		_yaw_from[i] = _yaw[i]
		_time[i] = DATA.STEP.fast
	for i in 2:
		_off[i] = 1.0
		_kept[i] = [_was_leg[i], _was_shin[i], _was_scale[i], _was_hip[i]]


## La jambe i va chercher sa semelle, genou vers la pointe du pied.
func _put(i: int, world: Transform3D, trunk: Transform3D, lift: float) -> void:
	var leg: Node3D = m.leg_l if i == 0 else m.leg_r
	var shin: Node3D = m.shin_l if i == 0 else m.shin_r
	var at: Vector3 = _at[i]
	var local := world.affine_inverse() * Vector3(at.x, world.origin.y, at.z)
	local.y = lift + _hop() + _tilt.x * local.x + _tilt.y * local.z
	var toes := world.basis.inverse() * Vector3(cos(_yaw[i]), 0, -sin(_yaw[i]))
	var back := trunk.affine_inverse()
	var k: float = _k * smoothstep(0.0, 1.0, _held[i])
	if k < 1.0:
		var now := trunk * leg.transform * shin.transform
		local = (now * SOLE).lerp(local, k)
		toes = now.basis.x.normalized().lerp(toes.normalized(), k)
	var pole := (back.basis * toes).normalized()
	m._limb(leg, shin, CharacterModel.THIGH, -SOLE.y, back * local, pole, -1.0)
	# (Pas de cheville : le tibia penché, la pointe ou le talon passerait sous le sol. La hanche remonte un peu, la jambe
	# se redresse et la semelle avec elle ; lever le pied plierait encore plus le genou.)
	for go in 5:
		var low := _sole_low(trunk * leg.transform * shin.transform)
		if low > -0.004:
			return
		var room := CharacterModel.HIP.y + float(DATA.PLANT.tuck) - leg.position.y
		if room > 0.001 and shin.rotation.z < -0.35:
			leg.position.y += minf(room, -low * 0.8)
		else:
			local.y -= low * 1.2
		m._limb(leg, shin, CharacterModel.THIGH, -SOLE.y, back * local, pole, -1.0)

