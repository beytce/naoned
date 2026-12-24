class_name BikePhysics
extends CarPhysics
## La conduite d'un deux-roues à moteur (étape 41) : les mêmes pneus et la même boîte qu'une voiture (CarPhysics), avec
## ce qu'une moto a de plus. Le bouton du saut lève la roue avant tout de suite : relâché aussitôt, les deux roues
## décollent (petit saut) ; tenu en accélérant, elle reste cabrée. En l'air, le nez suit la trajectoire.
## Les réglages de chacune sont dans data/handling.gd (hop, rear).

## Appui plus court que ça (s) : un saut. Au-delà : roue arrière.
const TAP := 0.2
## Vitesse où la roue avant se lève et retombe (rad/s).
const RISE := 3.4
const DROP := 2.9
## Il faut rouler un peu pour tenir la roue en l'air (m/s).
const WHEELIE_FROM := 3.0
## Cabrée, elle ne tourne presque plus.
const STEER_LEFT := 0.35

## Roue avant levée (rad) et depuis combien de mètres elle l'est.
var rear_up := 0.0
var wheelie_m := 0.0
## Dernière roue arrière finie (m), lue puis vidée par le jeu.
var wheelie_done := 0.0
## Roue arrière décollée par un gros freinage de l'avant (rad), nez en l'air (rad, + vers le haut).
var stoppie := 0.0
var nose := 0.0
## Un saut vient de partir (lu puis vidé par le jeu).
var hopped := false
var _held := 0.0


func step(delta: float, controls: Dictionary, top: float) -> void:
	var held: bool = controls.get("lift", false)
	var gas: float = controls.get("throttle", 0.0)
	var on_ground := air < 0.05
	if held:
		_held += delta
	elif _held > 0.0:
		if _held < TAP and on_ground:
			_vz = maxf(_vz, 0.0) + float(h.get("hop", 3.4))
			hopped = true
		_held = 0.0
	var speed := vel.length()
	var want := 0.0
	if held and on_ground and not controls.is_empty() and gas > -0.05 and not controls.get("handbrake", false):
		# Au début le geste suffit ; ensuite, c'est le moteur qui la tient en l'air.
		var able := smoothstep(WHEELIE_FROM * 0.5, WHEELIE_FROM, speed) if _held > TAP else 0.6
		want = float(h.get("rear", 0.55)) * able * (0.55 + 0.45 * clampf(gas, 0.0, 1.0)) + (0.035 * sin(_held * 5.2) if _held > 0.5 else 0.0)
	rear_up = move_toward(rear_up, want, delta * (RISE if want > rear_up else DROP * (0.45 + rear_up)))
	if rear_up > 0.2 and speed > WHEELIE_FROM and on_ground:
		wheelie_m += speed * delta
	elif wheelie_m > 0.0 and rear_up < 0.05:
		wheelie_done = wheelie_m
		wheelie_m = 0.0
	stoppie = move_toward(stoppie, 0.16 * smoothstep(13.0, 21.0, -_ax) * smoothstep(5.0, 10.0, speed) if on_ground and gas < -0.6 else 0.0, delta * 1.2)
	nose = lerpf(nose, clampf(atan2(_vz, maxf(speed, 5.0)) * 0.6, -0.4, 0.5) if not on_ground else 0.0, 1.0 - exp(-(5.0 if not on_ground else 16.0) * delta))
	if rear_up > 0.05 and not controls.is_empty():
		controls = controls.duplicate()
		var k := smoothstep(0.05, 0.4, rear_up)
		controls["steer"] = float(controls.get("steer", 0.0)) * lerpf(1.0, STEER_LEFT, k)
		controls["pivot"] = float(controls.get("pivot", 0.0)) * (1.0 - k)
	super.step(delta, controls, top)


func _vertical(delta: float) -> void:
	if world != null:
		super._vertical(delta)
		return
	# Essais sans la ville : un sol plat.
	if is_nan(_y):
		_y = 0.0
	_vz -= FALL * delta
	_y += _vz * delta
	if _y <= 0.0:
		if _peak > 0.08:
			land_force = -_vz
			land_count += 1
			landed = maxf(landed, land_force)
		_y = 0.0
		_vz = 0.0
		_peak = 0.0
	air = _y
	_peak = maxf(_peak, air)
