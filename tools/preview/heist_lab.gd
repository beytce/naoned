extends SceneTree
## Banc des casses (étape 38) : chaque coup est-il faisable la nuit sans donner l'alarme et sans toucher aux vigiles ?
## On cherche un chemin dans l'espace et le temps (cases de 60 cm, pas de 0,1 s) entre les lumières et les faisceaux,
## avec un arrêt devant chaque serrure, en comptant la jauge « repéré » (au plus 80 %). Deux fois : courant allumé,
## puis courant coupé (il ne reste que les vigiles).
## godot --headless -s tools/preview/heist_lab.gd -- banque_quais,perle      (rien : tous les coups)
var CELL := 0.6
const DT := 0.1

var w: ZoneWorld
var people: NpcManager
var h: Heists
var who := Player.new()
## Jauge en arrivant à l'étape suivante, et la plus haute tolérée.
var carried := 0.0
var most := 0.8


func _initialize() -> void:
	_run()


func _run() -> void:
	# Dans un tour de physique : les vigiles y avancent d'un soixantième de seconde.
	await physics_frame
	var args := OS.get_cmdline_user_args()
	w = ZoneWorld.new(preload("res://data/city.gd").MAP)
	people = NpcManager.new(w)
	root.add_child(people)
	h = Heists.new(w, people)
	h.is_open = func(_x): return false
	for id: String in (args[0].split(",") if not args.is_empty() else Heists.DATA.ORDER):
		CELL = 0.8 if h.sites[id].it.def.has("hall") else 0.6
		for m: float in ([0.5, 0.85] if CELL > 0.7 else [0.02, 0.4, 0.8]):
			most = m
			_try(h.sites[id], true)
			_try(h.sites[id], false)
	quit()


## Portes ouvertes par le cambrioleur : le jeu les referme quand personne n'est dedans, pas ici.
var opened := {}


func _step(n: int) -> void:
	for i in n:
		h.update(1.0 / 60.0, who, null)
	for key: String in opened:
		if not h.door_open(opened[key], key):
			h._set_door(opened[key], key, true)


func _try(site: Dictionary, powered: bool) -> void:
	opened.clear()
	h._set_door(site, "staff_door", false)
	h._set_door(site, "vault_door", false)
	site.power_off = 0.0 if powered else 99999.0
	who.pos2 = (site.street as Vector2) + Vector2(0, 3)
	_step(30)
	var gate := h.door_rect(site, "gate").get_center() - Vector2(0, 1.0)
	if site.it.def.has("hall"):
		gate = w.halls.hall((site.it.inner as Rect2).get_center()).landing - Vector2(0, 1.6)
	var legs := []
	carried = 0.0
	var staff := h.door_rect(site, "staff_door")
	var vault := h.door_rect(site, "vault_door")
	if staff.size != Vector2.ZERO:
		legs.append(["porte de service", staff.get_center() + Vector2(0, 0.9), 1.6, "staff_door"])
		legs.append(["coffre", vault.get_center() + Vector2(0, 0.9), 2.2, "vault_door"])
		legs.append(["butin", site.loot[0].pos, 1.2, ""])
	else:
		for i in site.showcases.size():
			var r: Rect2 = site.showcases[i].rect
			legs.append(["vitrine %d" % (i + 1), r.get_center() + ((site.it.inner as Rect2).get_center() - r.get_center()).normalized() * 1.0, 2.0, ""])
		for l: Dictionary in site.loot:
			legs.append(["diadème", l.pos + Vector2(0, 0.6), 1.2, ""])
	legs.append(["sortie", gate, 0.1, ""])
	var from: Vector2 = gate
	var line := "%s (niveau %d, courant %s)" % [site.id, site.level, "allumé" if powered else "coupé"]
	for leg: Array in legs:
		var t := _walk(site, from, leg[1], leg[2])
		line += " · %s %s" % [leg[0], "%.1f s" % t if t >= 0.0 else "IMPOSSIBLE"]
		if leg[3] != "":
			h._set_door(site, leg[3], true)
			opened[leg[3]] = site
		from = leg[1]
	print("jauge %.2f  " % most, line)


## Temps pour aller de a à b sans être vu, et y rester stay secondes (90 s au plus) ; -1 : impossible.
func _walk(site: Dictionary, a: Vector2, b: Vector2, stay: float) -> float:
	var inner: Rect2 = site.it.inner
	var cols := int(inner.size.x / CELL)
	var rows := int(inner.size.y / CELL)
	var at := func(i: int) -> Vector2: return inner.position + (Vector2(i % cols, i / cols) + Vector2(0.5, 0.5)) * CELL
	var free := PackedByteArray()
	for i in cols * rows:
		free.append(0 if w.blocked(at.call(i), 0.3) else 1)
	# Jauge la plus basse avec laquelle on peut être sur chaque case (2 : hors d'atteinte).
	carried = minf(carried, most)
	var here := PackedFloat32Array()
	here.resize(cols * rows)
	here.fill(2.0)
	for i in cols * rows:
		if free[i] and (at.call(i) as Vector2).distance_to(a) < maxf(0.9, CELL * 1.4):
			here[i] = carried
	if not here.has(carried):
		return -1.0
	var stop := {}
	for i in cols * rows:
		if free[i] and (at.call(i) as Vector2).distance_to(b) < 1.1:
			stop[i] = 0.0
	var lit := PackedFloat32Array()
	for k in 900:
		_step(6)
		if k % 2 == 0:
			lit.resize(0)
			lit.resize(cols * rows)
			var blinds := h._blinds(site)
			var eyes := []
			for c: Dictionary in (site.cameras if site.power_off <= 0.0 else []):
				eyes.append([c.pos, c.dir, Heists.RULES.CAMERA_HALF_ANGLE, Heists.DATA.CAMERA_REACH, DT / float(site.lv.cam)])
			for n: Npc in site.guards:
				eyes.append([n.pos2, n.facing, Heists.RULES.GUARD_HALF_ANGLE, Heists.RULES.GUARD_SIGHT, DT / float(site.lv.spot)])
			for i in cols * rows:
				if not free[i]:
					continue
				var p: Vector2 = at.call(i)
				for e: Array in eyes:
					var rel: Vector2 = p - e[0]
					if rel.length() < e[3] and absf(angle_difference(e[1], rel.angle())) < e[2] and rel.length() <= h.sight(site, blinds, e[0], rel.angle(), e[3]):
						lit[i] = maxf(lit[i], e[4] * lerpf(1.5, 0.75, rel.length() / e[3]))
			for j in site.lasers.size():
				var l := h.beam(site, j)
				if l.on and not l.low:
					for i in cols * rows:
						if Geometry2D.get_closest_point_to_segment(at.call(i), l.a, l.b).distance_to(at.call(i)) < 0.4:
							lit[i] = 9.0
		var next := here.duplicate()
		for i in cols * rows:
			if here[i] > most:
				continue
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					var x: int = i % cols + dx
					var y: int = i / cols + dy
					if x >= 0 and y >= 0 and x < cols and y < rows and free[y * cols + x]:
						next[y * cols + x] = minf(next[y * cols + x], here[i])
		for i in cols * rows:
			if next[i] <= most:
				next[i] = next[i] + lit[i] if lit[i] > 0.0 else maxf(0.0, next[i] - Heists.DATA.CALM * DT)
				if next[i] > most:
					next[i] = 2.0
		here = next
		for i: int in stop:
			stop[i] = float(stop[i]) + DT if here[i] <= most else 0.0
			if stop[i] >= stay:
				carried = here[i]
				return (k + 1) * DT
	return -1.0
