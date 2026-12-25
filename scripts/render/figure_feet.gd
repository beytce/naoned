class_name FigureFeet
extends RefCounted
## Les pieds d'une figurine arrêtée (retour du porteur : « les pieds bougent tout seuls quand il est à l'arrêt »).
## À l'arrêt, chaque semelle reste où elle est posée : le corps respire, se penche, change d'appui ou frappe au-dessus,
## les jambes suivent. Si le corps tourne ou se déplace trop, un pied se lève et fait un vrai pas, puis l'autre ; jamais
## les deux à la fois, jamais de glissade. CharacterModel.animate appelle hold tout à la fin. Affichage seulement ;
## réglages : data/gestures.gd (PLANT, STEP).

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


func let_go() -> void:
	if _k > 0.0 or _scaled:
		_k = 0.0
		_loose()


func _loose() -> void:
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
	var stays: bool = speed < DATA.PLANT.speed or reels
	quick = quick or reels
	_k = move_toward(_k, 1.0 if stays else 0.0, delta / (0.07 if stays else 0.05))
	if _k <= 0.0:
		_loose()
		return
	var world := m.global_transform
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
	# Un seul pied à la fois : celui qui est le plus mal posé.
	if _t[0] < 0.0 and _t[1] < 0.0:
		var i := 0 if off[0] >= off[1] else 1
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
			lift = sin(u * PI) * DATA.STEP.lift
			if _t[i] >= 1.0:
				_t[i] = -1.0
		_put(i, world, trunk, lift)
	_scaled = true


## La jambe i va chercher sa semelle, genou vers la pointe du pied.
func _put(i: int, world: Transform3D, trunk: Transform3D, lift: float) -> void:
	var leg: Node3D = m.leg_l if i == 0 else m.leg_r
	var shin: Node3D = m.shin_l if i == 0 else m.shin_r
	var at: Vector3 = _at[i]
	var local := world.affine_inverse() * Vector3(at.x, world.origin.y, at.z)
	local.y = lift
	var toes := world.basis.inverse() * Vector3(cos(_yaw[i]), 0, -sin(_yaw[i]))
	var back := trunk.affine_inverse()
	var k: float = _k * smoothstep(0.0, 1.0, _held[i])
	if k < 1.0:
		var now := trunk * leg.transform * shin.transform
		local = (now * SOLE).lerp(local, k)
		toes = now.basis.x.normalized().lerp(toes.normalized(), k)
	var pole := (back.basis * toes).normalized()
	m._limb(leg, shin, CharacterModel.THIGH, -SOLE.y, back * local, pole, -1.0)
	# (Pas de cheville : le tibia penché, la pointe ou le talon passerait sous le sol.)
	for go in 5:
		var foot := trunk * leg.transform * shin.transform
		var low := 0.0
		for p: Vector3 in FigureLife.SOLE:
			low = minf(low, (foot * p).y)
		if low > -0.004:
			return
		local.y -= low * 1.5
		m._limb(leg, shin, CharacterModel.THIGH, -SOLE.y, back * local, pole, -1.0)
