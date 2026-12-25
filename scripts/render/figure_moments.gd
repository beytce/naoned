class_name FigureMoments
extends RefCounted
## Les gestes des rencontres de rue (étape 41) : faire du stop, appeler au secours, se pencher sur un moteur, pousser une
## voiture, lire un plan, prendre une photo, applaudir, arracher un sac, remercier… Même règle que FigureTasks, qui
## appelle ces poses quand il ne connaît pas le geste demandé : posées après la marche, sans rien changer au jeu.
## Repère du corps : x devant, y en haut, z à droite, en unités de figurine. k : part du geste (0 … 1).

## Le plateau du serveur, dans le repère du corps : on le pose là, bien à plat (Gala).
const TRAY := Vector3(0.36, 0.6, 0.3)

## Les deux mains sur la tête : bras courts et grosse tête, elles se posent sur les côtés.
static func _on_the_head(f: FigureTasks, k: float, shake: float) -> void:
	var a := f.m.gestures()
	for side: float in [1.0, -1.0]:
		var arm := f.m.arm_r if side > 0.0 else f.m.arm_l
		arm.scale = Vector3.ONE * lerpf(1.0, 1.3, k)
		a.reach(side > 0.0, Vector3(0.14, 1.0 + 0.008 * shake, side * 0.4), k, Vector3(0.6, -0.4, side))
	a._punched = true


## Gestes d'une traite (durées : TASK dans data/gestures.gd). u : avancement de l'action.
static func shot(f: FigureTasks, id: String, u: float, k: float) -> void:
	var m := f.m
	var a := m.gestures()
	match id:
		"fist":
			# Gagné : le poing serré qu'on ramène à soi, un petit bond du buste.
			var jab := sin(u * PI * 3.0)
			a.reach(true, Vector3(0.3, 0.92 + 0.12 * absf(jab), 0.2), k, Vector3(-0.3, -0.9, 0.7))
			a.reach(false, Vector3(0.2, 0.62, -0.22), k, Vector3(-0.5, -0.4, -1.0))
			m.body.position.y += 0.03 * absf(jab) * k
			m.head.rotation.z += 0.12 * k
		"dance_left", "dance_right":
			# Glissé de côté : un grand pas, les deux bras balayent, la tête suit.
			var s := -1.0 if id == "dance_left" else 1.0
			var go := sin(u * PI)
			m.body.position.z -= s * 0.26 * go * k
			m.body.position.y += 0.07 * go * k
			m.body.rotation.x += s * 0.34 * go * k
			m.body.rotation.y += s * 0.3 * go * k
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.3, 0.8 + 0.16 * go, side * 0.24 - s * 0.44 * go), k, Vector3(-0.3, -0.7, side))
			FigureTasks._turn(m.leg_l, 0.34 * go, k)
			FigureTasks._turn(m.leg_r, -0.34 * go, k)
		"dance_up":
			# Les deux bras au ciel, un vrai bond. Ouverts en V : la tête est large, elle cacherait des bras serrés.
			var go := sin(u * PI)
			m.body.position.y += 0.26 * go * k
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.22 + 0.06 * go, 0.85 + 0.4 * go, side * (0.42 + 0.22 * go)), k, Vector3(-0.3, -0.6, side))
				FigureTasks._turn(m.leg_l if side > 0.0 else m.leg_r, 0.3 * go, k)
				FigureTasks._turn(m.shin_l if side > 0.0 else m.shin_r, -0.8 * go, k)
			m.head.rotation.z += 0.2 * go * k
		"dance_down":
			# Au ras du sol, une main par terre, puis il remonte d'un coup.
			var go := sin(minf(1.0, u * 1.2) * PI)
			f._squat(0.62 * go * k)
			m.body.rotation.z -= 0.24 * go * k
			a.reach(true, Vector3(0.36, lerpf(0.8, 0.28, go), 0.22), k, Vector3(-0.5, 0.2, 1.0))
			a.reach(false, Vector3(-0.1, 0.8 + 0.3 * go, -0.46), k, Vector3(-0.3, 0.2, -1.0))
		"dance_spin":
			# Un tour complet, les bras rentrés puis ouverts.
			var go := sin(u * PI)
			m.body.rotation.y += TAU * smoothstep(0.0, 1.0, u) * (1.0 if k > 0.0 else 0.0)
			m.body.position.y += 0.2 * go * k
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.1, 0.78 + 0.16 * go, side * lerpf(0.36, 0.68, go)), k, Vector3(-0.2, -0.5, side))
			FigureTasks._turn(m.shin_l, -0.9 * go, k)
		"dance_slip":
			# Raté : il bat des bras, un genou lâche.
			var go := sin(u * PI)
			m.body.rotation.x += 0.3 * go * k
			f._squat(0.26 * go * k)
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.1, 0.82 + side * 0.2 * go, side * 0.52), k, Vector3(-0.2, 0.2, side))
		"snatch":
			# Il plonge vers le sac, l'empoigne à deux mains et l'arrache d'un tour d'épaules.
			var pull := smoothstep(0.35, 1.0, u)
			m.body.rotation.z -= lerpf(0.42, -0.16, pull) * k
			m.body.rotation.y += lerpf(0.0, 0.7, pull) * k
			FigureTasks._turn(m.leg_l, 0.75, k * (1.0 - pull))
			FigureTasks._turn(m.shin_l, -0.7, k * (1.0 - pull))
			FigureTasks._turn(m.leg_r, -0.45, k * (1.0 - pull))
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.46, 0.5, side * 0.07).lerp(Vector3(0.14, 0.6, side * 0.1 + 0.1), pull), k, Vector3(-0.5, -0.2, side))
		"tugged":
			# On lui arrache le sac : les bras partent avec, elle bascule en avant, puis porte les mains à sa tête.
			var gone := smoothstep(0.3, 0.55, u)
			m.body.rotation.z -= 0.44 * k * (1.0 - gone)
			m.body.rotation.z += 0.12 * k * gone
			FigureTasks._turn(m.leg_l, 0.6, k * (1.0 - gone))
			FigureTasks._turn(m.shin_l, -0.5, k * (1.0 - gone))
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.48, 0.52, side * 0.08).lerp(Vector3(0.12, 1.08, side * 0.3), gone), k, Vector3(-0.3, -0.4, side))
			m.head.rotation.z += 0.2 * k * gone
		"stoop":
			# Il se baisse, attrape ce qui est par terre et se redresse avec.
			var down := sin(clampf(u / 0.9, 0.0, 1.0) * PI)
			f._squat(0.5 * down * k)
			m.body.rotation.z -= 0.62 * down * k
			m.head.rotation.z += 0.2 * down * k
			var s := 1.0 if f._right else -1.0
			a.reach(f._right, Vector3(0.2, 0.5, 0.24 * s).lerp(Vector3(0.36, 0.12, 0.08 * s), down), k, Vector3(-0.4, -0.2, s))
		"give":
			# Il tend ce qu'il a en main, le buste un peu en avant.
			a.reach(true, Vector3(0.14, 0.5, 0.2).lerp(Vector3(0.42, 0.62, 0.05), smoothstep(0.0, 0.7, u)), k, Vector3(-0.3, -0.4, 1.0))
			m.body.rotation.z -= 0.12 * k * u
			m.head.rotation.z -= 0.08 * k
		"hand_over":
			# De la main libre, il prend une coupe sur son plateau et la tend.
			a.reach(false, (TRAY + Vector3(0.05, 0.12, -0.12)).lerp(Vector3(0.45, 0.66, -0.06), smoothstep(0.35, 0.85, u)), k, Vector3(-0.2, -0.8, -1.0))
			m.body.rotation.y += lerpf(-0.12, 0.16, u) * k
			m.body.rotation.z -= 0.1 * k * u
			m.head.rotation.z -= 0.06 * k
		"unbell":
			# Il soulève le globe à deux mains, le pose à côté, puis referme les bras sur ce qu'il y avait dessous.
			var over := smoothstep(0.1, 0.4, u)
			var side_step := smoothstep(0.35, 0.6, u)
			var take := smoothstep(0.62, 0.9, u)
			for side: float in [1.0, -1.0]:
				var up := Vector3(0.44, lerpf(0.72, 0.98, over), side * 0.15 + side_step * 0.24)
				a.reach(side > 0.0, up.lerp(Vector3(0.42, 0.7, side * 0.1), take), k, Vector3(-0.4, -0.4, side))
			m.body.rotation.y += -0.3 * side_step * (1.0 - take) * k
			m.head.rotation.z += 0.08 * over * k
		"thank":
			# La main sur le cœur, il s'incline, puis relève la tête en souriant.
			var bow := sin(clampf(u / 0.8, 0.0, 1.0) * PI)
			a.reach(true, Vector3(a.ahead(0.66, 0.0) + 0.02, 0.66, -0.05), k, Vector3(-0.2, -0.7, 1.0))
			m.body.rotation.z -= 0.36 * bow * k
			m.head.rotation.z -= 0.14 * bow * k
			if u > 0.6 and m.life:
				m.vital().feel("happy")
		"hug":
			# Elle le serre dans ses bras, sur la pointe des pieds.
			var near := smoothstep(0.0, 0.35, u) * (1.0 - smoothstep(0.8, 1.0, u))
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.34, 0.72, side * lerpf(0.42, 0.13, near)), k, Vector3(-0.1, -0.5, side))
			m.body.rotation.z -= 0.12 * near * k
			m.body.position.y += 0.03 * near * k
			m.head.rotation.x += 0.2 * near * k
		"shove":
			# Les deux paumes en avant, tout le poids derrière.
			var push := smoothstep(0.0, 0.5, u)
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.12, 0.66, side * 0.2).lerp(Vector3(0.48, 0.7, side * 0.12), push), k, Vector3(-0.6, -0.1, side))
			m.body.rotation.z -= lerpf(-0.1, 0.3, push) * k
			FigureTasks._turn(m.leg_l, 0.6, k * push)
			FigureTasks._turn(m.shin_l, -0.4, k * push)
		"tear":
			# Il attrape le papier par le haut et l'arrache d'un coup vers le bas.
			var rip := smoothstep(0.35, 0.75, u)
			var top := f._reachable(f.at, 0.98, 0.7)
			var s := 1.0 if f._right else -1.0
			a.reach(f._right, top.lerp(Vector3(0.1, 0.42, 0.3 * s), rip), k, Vector3(-0.4, -0.4, s))
			m.body.rotation.z -= (0.06 + 0.12 * rip) * k
			m.body.rotation.y -= 0.24 * rip * k * s
			m.head.rotation.z += 0.12 * k * (1.0 - rip)
		"despair":
			# Les deux mains sur la tête.
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.1, 1.12, side * 0.27), k, Vector3(-0.2, -0.3, side))
			m.body.rotation.z += 0.08 * k
			m.head.rotation.y += sin(f.t * 5.0) * 0.16 * k
		"salute":
			# Deux doigts à la tempe.
			var off := smoothstep(0.6, 1.0, u)
			a.reach(true, Vector3(0.2, 1.02, 0.26).lerp(Vector3(0.4, 1.06, 0.34), off), k, Vector3(0.0, -0.5, 1.0))
			m.head.rotation.z += 0.06 * k
		"point":
			# Il montre du doigt un endroit (at).
			var q := f._in_body(f.at) if f.at != Vector3.INF else Vector3(1.0, 0.8, 0.2)
			var way := Vector3(maxf(q.x, -0.2), 0.0, q.z).normalized()
			var right := way.z >= 0.0
			a.reach(right, Vector3(way.x * 0.46, 0.86, way.z * 0.46 + (0.14 if right else -0.14)), k, Vector3(-0.2, -0.6, 1.0 if right else -1.0))
			m.head.rotation.y -= atan2(way.z, way.x) * 0.6 * k
			m.body.rotation.y -= atan2(way.z, way.x) * 0.2 * k
		"kick":
			# Un bon coup de pied dans le pneu.
			var hit := sin(clampf(u, 0.0, 1.0) * PI)
			FigureTasks._turn(m.leg_r, lerpf(-0.5, 1.05, u), k)
			FigureTasks._turn(m.shin_r, lerpf(-1.1, -0.1, u), k)
			m.body.rotation.z += 0.16 * hit * k
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.05, 0.62, side * 0.4), k, Vector3(-0.4, -0.2, side))
		"flagdrop":
			# Le drapeau s'abat d'un grand geste, tout le corps derrière, puis il se redresse.
			var fall := smoothstep(0.0, 0.3, u)
			var back := smoothstep(0.6, 1.0, u)
			a.reach(true, Vector3(0.04, 1.42, 0.26).lerp(Vector3(0.42, 0.2, -0.12), fall).lerp(Vector3(0.12, 0.5, 0.34), back), k, Vector3(-0.2, -0.3, 1.0))
			m.body.rotation.z -= 0.5 * fall * (1.0 - back) * k
			m.body.rotation.y += 0.3 * fall * (1.0 - back) * k
			FigureTasks._turn(m.leg_l, 0.6, k * fall * (1.0 - back))
			FigureTasks._turn(m.shin_l, -0.5, k * fall * (1.0 - back))
			FigureTasks._turn(m.leg_r, -0.4, k * fall * (1.0 - back))
		"plead":
			# Les mains jointes, il supplie en se balançant.
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.3, 0.76 + sin(f.t * 12.0) * 0.02, side * 0.035), k, Vector3(-0.2, -0.8, side))
			m.body.rotation.z -= 0.14 * k
			m.head.rotation.z += 0.12 * k


## Poses qui durent (work). time : secondes de la figurine.
static func work(f: FigureTasks, id: String, k: float, time: float) -> void:
	var m := f.m
	var a := m.gestures()
	match id:
		"hitch":
			# Le pouce vers la route, la pancarte contre lui ; il suit les voitures des yeux.
			var wag := sin(time * 3.2) * 0.03 * smoothstep(0.2, 0.8, sin(time * 0.9))
			a.reach(false, Vector3(0.26, 0.86 + wag, -0.46), k, Vector3(-0.3, -0.6, -1.0))
			m.hold_prop("m_sign_0", k > 0.3)
			a.reach(true, Vector3(0.28, 0.5, 0.1), k, Vector3(-0.3, -0.7, 1.0))
			m.head.rotation.y += sin(time * 0.7) * 0.5 * k
		"wave":
			# Au secours ! Les deux bras se croisent au-dessus de la tête.
			var open := 0.5 + 0.5 * sin(time * 6.5)
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.06, lerpf(1.42, 1.2, open), side * lerpf(0.06, 0.46, open)), k, Vector3(-0.1, 0.0, side))
			m.body.position.y += 0.02 * absf(sin(time * 6.5)) * k
			m.head.rotation.z += 0.1 * k
		"hail":
			# Un seul bras levé, il se dresse pour qu'on le voie.
			a.reach(true, Vector3(0.12, 1.36, 0.3 + sin(time * 8.0) * 0.12), k, Vector3(-0.1, 0.0, 1.0))
			m.body.position.y += 0.015 * absf(sin(time * 4.0)) * k
		"mend":
			# Plié en deux sur le moteur, les mains qui cherchent, un coup d'œil dépité de temps en temps.
			var look := smoothstep(0.75, 0.95, sin(time * 0.8))
			m.body.rotation.z -= lerpf(0.72, 0.2, look) * k
			m.head.rotation.z += lerpf(0.1, 0.0, look) * k
			for side: float in [1.0, -1.0]:
				var fiddle := Vector3(0.44, 0.44, side * 0.16) + Vector3(sin(time * 5.0 + side * 2.0) * 0.03, sin(time * 7.0 + side) * 0.025, cos(time * 4.0 + side) * 0.04)
				a.reach(side > 0.0, fiddle.lerp(Vector3(0.1, 0.56, side * 0.32), look), k, Vector3(-0.5, 0.1, side))
			FigureTasks._turn(m.leg_r, -0.28, k * (1.0 - look))
		"push":
			# Les mains à plat, le buste couché, une jambe après l'autre qui pousse le sol.
			m.body.rotation.z -= 0.5 * k
			m.head.rotation.z += 0.24 * k
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.44, 0.56, side * 0.17), k, Vector3(-0.5, -0.3, side))
			if f._pace < 0.1:
				FigureTasks._turn(m.leg_l, 0.55, k)
				FigureTasks._turn(m.shin_l, -0.7, k)
				FigureTasks._turn(m.leg_r, -0.42, k)
				FigureTasks._turn(m.shin_r, -0.2, k)
				m.body.position.x += 0.012 * sin(time * 16.0) * k
		"map":
			# Le plan à deux mains ; il le lit, relève la tête, cherche la rue, le retourne.
			var up := smoothstep(0.1, 0.35, sin(time * 0.75))
			m.hold_prop("m_map_0", k > 0.3)
			a.reach(true, Vector3(0.34, 0.6 + 0.02 * sin(time * 2.0), 0.1), k, Vector3(-0.3, -0.6, 1.0))
			a.reach(false, Vector3(0.34, 0.6 + 0.02 * sin(time * 2.0), -0.13), k, Vector3(-0.3, -0.6, -1.0))
			m.head.rotation.z -= 0.36 * (1.0 - up) * k
			m.head.rotation.y += sin(time * 0.9) * 0.75 * up * k
		"shoot":
			# L'appareil à l'œil, un genou plié ; il se décale d'un rien pour cadrer.
			m.hold_prop("m_camera_0", k > 0.3)
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.38, 0.94, side * 0.07 + 0.02), k, Vector3(-0.1, -0.8, side))
			m.body.rotation.x += sin(time * 0.9) * 0.05 * k
			f._squat(0.22 * k)
			m.body.rotation.z += 0.08 * k
		"clap":
			var beat := absf(sin(time * 9.0))
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.32, 0.8, side * lerpf(0.02, 0.2, beat)), k, Vector3(-0.2, -0.7, side))
			m.body.position.y += 0.015 * absf(sin(time * 4.5)) * k
			if m.life:
				m.vital().feel("happy")
		"cheer":
			var up := absf(sin(time * 5.0))
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.08, 1.22 + 0.16 * up, side * 0.36), k, Vector3(-0.1, 0.0, side))
			m.body.position.y += 0.06 * up * k
			if m.life:
				m.vital().feel("happy")
		"flag":
			# Le drapeau tenu haut, le bras tendu ; il monte un peu sur la pointe des pieds à chaque chiffre.
			a.reach(true, Vector3(0.04, 1.42 + 0.02 * sin(time * 3.0), 0.26), k, Vector3(-0.1, 0.0, 1.0))
			a.reach(false, Vector3(0.02, 0.56, -0.3), k, Vector3(-0.6, 0.0, -1.0))
			m.body.position.y += 0.025 * maxf(0.0, sin(time * TAU / 0.95)) * k
			m.head.rotation.z += 0.05 * k
		"checker":
			# Le damier brandi à grands gestes, d'un côté à l'autre.
			var swing := sin(time * 6.2)
			a.reach(true, Vector3(0.22 + 0.1 * absf(swing), 1.22, 0.1 + 0.36 * swing), k, Vector3(-0.1, -0.1, 1.0))
			m.body.rotation.y += 0.16 * swing * k
			m.body.position.y += 0.04 * absf(cos(time * 6.2)) * k
			if m.life:
				m.vital().feel("happy")
		"trophy":
			# La coupe brandie à bout de bras, à côté de la tête (elle est trop grosse pour passer devant), l'autre poing
			# en l'air ; il la fait danser.
			for side: float in [1.0, -1.0]:
				var cup := (side < 0.0) == m.prop_left
				var beat := sin(time * 7.0 + (0.0 if cup else 1.2))
				a.reach(side > 0.0, Vector3(0.14, 1.05 + 0.1 * beat if cup else 0.92 + 0.16 * beat, side * (0.46 - 0.05 * beat)), k, Vector3(-0.1, -0.4, side))
			m.body.position.y += 0.05 * absf(sin(time * 7.0)) * k
			m.body.rotation.x += 0.08 * sin(time * 3.5) * k
			if m.life:
				m.vital().feel("happy")
		"cradle":
			# Un chat (ou un agneau) dans les bras, tenu contre lui.
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.24, 0.5 + 0.03 * side, side * 0.1), k, Vector3(-0.3, -0.7, side))
			m.head.rotation.z -= 0.14 * k
		"cuffed":
			# Les poignets attachés dans le dos.
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(-0.2, 0.42, side * 0.06), k, Vector3(-0.6, 0.0, side))
			m.body.rotation.z -= 0.1 * k
		"argue":
			# Le doigt accusateur, puis les bras au ciel ; jamais tout à fait en rythme.
			var turn := sin(time * 1.9)
			m.body.rotation.z -= (0.1 + 0.08 * absf(turn)) * k
			if turn > 0.0:
				a.reach(true, Vector3(0.44, 0.78 + 0.05 * sin(time * 14.0), 0.08), k, Vector3(-0.3, -0.6, 1.0))
				a.reach(false, Vector3(0.06, 0.46, -0.32), k, Vector3(-0.6, 0.0, -1.0))
			else:
				for side: float in [1.0, -1.0]:
					a.reach(side > 0.0, Vector3(0.2, 0.86 + 0.06 * sin(time * 9.0), side * 0.4), k, Vector3(-0.3, -0.6, side))
			m.head.rotation.z += 0.06 * sin(time * 9.0) * k
			if m.life:
				m.vital().feel("angry")
		"cower":
			# Accroupi, tout petit, les mains sur la tête ; il tremble et risque un œil de temps en temps.
			var peep := smoothstep(0.75, 1.0, sin(time * 0.9 + f.phase))
			var shake := sin(time * 27.0 + f.phase * 3.0)
			f._squat(lerpf(0.72, 0.6, peep) * k)
			m.body.rotation.y += 0.02 * shake * k
			m.head.rotation.z += lerpf(-0.12, 0.16, peep) * k
			m.head.rotation.x += 0.02 * shake * k
			_on_the_head(f, k, shake)
		"duck":
			# À terre : à genoux, plié sur lui-même, la tête dans les bras.
			var shake := sin(time * 30.0 + f.phase * 3.0)
			f._squat(1.0 * k)
			m.body.rotation.z -= 0.34 * k
			m.body.rotation.y += 0.018 * shake * k
			m.head.rotation.z -= 0.2 * k
			_on_the_head(f, k, shake)
		"scream":
			# Figé, les mains aux joues, il crie en reculant le buste.
			var shake := sin(time * 34.0)
			m.body.rotation.z += 0.16 * k
			m.body.position.y += 0.02 * k
			m.head.rotation.z += (0.16 + 0.03 * shake) * k
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.2, 0.9 + 0.008 * shake, side * 0.33), k, Vector3(0.1, -0.9, side))
		"ward":
			# Il recule, les deux mains devant lui : « non, non ».
			var no := sin(time * 11.0 + f.phase)
			m.body.rotation.z += 0.2 * k
			m.head.rotation.z -= 0.06 * k
			m.head.rotation.y += 0.12 * sin(time * 8.0) * k
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.42 + 0.03 * no * side, 0.76 + 0.02 * no, side * 0.2), k, Vector3(-0.3, -0.8, side))
		"corner":
			# Dos au mur : ratatiné, de biais, un bras replié devant le visage, l'autre main tendue ; il tremble de tout son
			# corps et regarde par-dessus son coude.
			var shake := sin(time * 31.0 + f.phase * 3.0)
			var peep := smoothstep(0.35, 0.8, sin(time * 1.3 + f.phase))
			f._squat(0.78 * k)
			m.body.rotation.z += 0.52 * k
			m.body.rotation.y += (0.32 + 0.022 * shake) * k
			m.head.rotation.x += 0.024 * shake * k
			m.head.rotation.z += lerpf(-0.2, 0.04, peep) * k
			m.arm_r.scale = Vector3.ONE * lerpf(1.0, 1.2, k)
			m.arm_l.scale = Vector3.ONE * lerpf(1.0, 1.15, k)
			a.reach(true, Vector3(0.4, lerpf(1.02, 0.84, peep) + 0.008 * shake, -0.02), k, Vector3(0.5, -0.5, 1.0))
			a.reach(false, Vector3(0.5, 0.72 + 0.014 * shake, -0.24), k, Vector3(-0.2, -0.8, -1.0))
			a._punched = true
		"crank":
			# Une manivelle à deux mains : tout le buste suit le tour.
			var ang := f.turn * TAU
			var hub := Vector3(0.4, 0.58, 0.0)
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, hub + Vector3(cos(ang) * 0.04, sin(ang) * 0.12, side * 0.06 + cos(ang) * 0.1), k, Vector3(-0.5, -0.2, side))
			m.body.rotation.z -= (0.16 + 0.1 * sin(ang)) * k
			m.head.rotation.z -= 0.06 * k
		"hose":
			# La lance à deux mains contre la hanche, bien campé ; la pression le repousse par saccades.
			var kick := sin(time * 31.0) * 0.008 + sin(time * 17.0) * 0.006
			a.reach(true, Vector3(0.2 + kick, 0.56, 0.17), k, Vector3(-0.7, 0.1, 1.0))
			a.reach(false, Vector3(0.5 + kick, 0.68 + kick, 0.05), k, Vector3(-0.3, -0.8, -0.8))
			m.body.rotation.z -= (0.2 + kick * 1.5) * k
			m.body.rotation.y += (0.14 + 0.05 * sin(time * 1.3)) * k
			m.head.rotation.y -= 0.12 * k
			if f._pace < 0.1:
				FigureTasks._turn(m.leg_l, 0.5, k)
				FigureTasks._turn(m.shin_l, -0.55, k)
				FigureTasks._turn(m.leg_r, -0.42, k)
				FigureTasks._turn(m.shin_r, -0.12, k)
				m.body.position.y -= 0.05 * k
		"hose_back":
			# Derrière lui, il retient le tuyau, tout son poids en arrière.
			var pull := sin(time * 13.0) * 0.008
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.36 + pull + side * 0.07, 0.36, 0.05 + side * 0.05), k, Vector3(-0.6, 0.0, side))
			m.body.rotation.z += 0.08 * k
			if f._pace < 0.1:
				FigureTasks._turn(m.leg_l, 0.46, k)
				FigureTasks._turn(m.shin_l, -0.2, k)
				FigureTasks._turn(m.leg_r, -0.1, k)
				FigureTasks._turn(m.shin_r, -0.35, k)
				m.body.position.y -= 0.04 * k
		"refuel":
			# Une main à la gâchette, dans le réservoir ; l'autre sur la hanche, le poids sur une jambe, il regarde le compteur.
			a.reach(true, Vector3(0.46, 0.47, 0.13), k, Vector3(-0.5, -0.1, 1.0))
			a.reach(false, Vector3(0.03, 0.5, -0.25), k, Vector3(-0.7, 0.2, -0.8))
			m.body.rotation.z -= 0.08 * k
			m.body.rotation.x += 0.05 * k
			m.head.rotation.y += lerpf(-0.15, 0.5, smoothstep(0.35, 0.75, sin(time * 0.9))) * k
			if f._pace < 0.1:
				FigureTasks._turn(m.leg_l, 0.2, k)
				FigureTasks._turn(m.shin_l, -0.32, k)
		"peer":
			# L'œil à la longue-vue : penché, un pied en arrière, les deux mains autour ; il la tourne avec tout le buste.
			var sweep := sin(time * 0.55) * 0.12
			m.body.rotation.z -= 0.2 * k
			m.body.rotation.y += sweep * k
			m.head.rotation.z -= 0.1 * k
			a.reach(true, Vector3(0.42, 0.72, 0.2), k, Vector3(-0.4, -0.6, 1.0))
			a.reach(false, Vector3(0.42, 0.72, -0.2), k, Vector3(-0.4, -0.6, -1.0))
			if f._pace < 0.1:
				FigureTasks._turn(m.leg_l, -0.3, k)
				FigureTasks._turn(m.leg_r, 0.18, k)
		"tyre":
			# Un genou à terre devant la roue : l'embout sur la valve, l'autre main sur le pneu.
			f._squat(1.12 * k)
			var press := sin(time * 7.0) * 0.012
			m.body.rotation.z -= 0.22 * k
			m.head.rotation.z -= 0.16 * k
			a.reach(true, Vector3(0.45, 0.24 + press, 0.1), k, Vector3(-0.5, 0.2, 1.0))
			a.reach(false, Vector3(0.42, 0.42, -0.12), k, Vector3(-0.6, 0.2, -1.0))
		"mallet":
			# Le maillet se lève, tombe sur la tôle, rebondit ; l'autre main tient l'aile.
			var beat := fposmod(time / 0.52, 1.0)
			var up := smoothstep(0.0, 0.45, beat) * (1.0 - smoothstep(0.62, 0.78, beat))
			m.body.rotation.z -= lerpf(0.42, 0.24, up) * k
			a.reach(true, Vector3(0.46, 0.46, 0.08).lerp(Vector3(0.22, 0.86, 0.3), up), k, Vector3(-0.6, 0.0, 1.0))
			a.reach(false, Vector3(0.44, 0.46, -0.2), k, Vector3(-0.5, 0.1, -1.0))
			m.head.rotation.z -= 0.1 * k
		"care":
			# À genoux près du blessé : une main au cou, puis les deux sur la poitrine, le regard qui va et vient.
			f._squat(1.12 * k)
			var press := smoothstep(0.2, 0.5, sin(time * 0.9))
			var pump := maxf(0.0, sin(time * 9.0)) * 0.035 * press
			a.reach(true, Vector3(0.46, 0.2 - pump, 0.05), k, Vector3(-0.3, 0.3, 1.0))
			a.reach(false, Vector3(lerpf(0.4, 0.47, press), 0.21 - pump, lerpf(-0.24, 0.0, press)), k, Vector3(-0.3, 0.3, -1.0))
			m.body.position.y -= pump * 0.5 * k
			m.head.rotation.z -= 0.12 * k
			m.head.rotation.y += sin(time * 0.55) * 0.22 * (1.0 - press) * k
		"raise_up":
			# Il soulève à deux : genoux pliés, bras tendus, puis il se redresse (turn : 0 au sol … 1 à hauteur de lit).
			var high := smoothstep(0.0, 1.0, f.turn)
			f._squat(lerpf(1.0, 0.1, high) * k)
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.46, lerpf(0.16, 0.56, high), side * 0.17), k, Vector3(-0.4, -0.2, side))
			m.body.rotation.z += 0.1 * sin(high * PI) * k
		"film":
			# Le téléphone à deux mains devant le visage ; il suit la scène et se décale pour mieux cadrer.
			f.film(k)
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.36, 0.94, side * 0.085), k, Vector3(-0.1, -0.9, side))
			m.body.rotation.x += sin(time * 0.8) * 0.05 * k
			m.body.rotation.y += sin(time * 0.5) * 0.08 * k
			m.head.rotation.z -= 0.03 * k
		"binoculars":
			m.hold_prop("m_binoculars_0", k > 0.3)
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.34, 0.97, side * 0.08), k, Vector3(-0.1, -0.8, side))
			m.head.rotation.y += sin(time * 0.6) * 0.3 * k
			m.body.rotation.y += sin(time * 0.6) * 0.15 * k
		"loaded":
			# Un cabas à chaque main : il se dandine, les épaules basses.
			m.body.rotation.x += sin(m.phase) * 0.07 * f._pace * k
			m.body.rotation.z -= 0.08 * k
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.04, 0.4, side * 0.3), k * 0.8, Vector3(-0.6, -0.2, side))
		"aim_at":
			# Il tient quelqu'un en respect : une lame, ou le doigt dans la poche.
			a.reach(true, Vector3(0.44, 0.7 + 0.015 * sin(time * 7.0), 0.1), k, Vector3(-0.4, -0.3, 1.0))
			m.body.rotation.z -= 0.14 * k
			m.body.rotation.y += 0.2 * k
			m.head.rotation.y -= 0.2 * k
			if m.life:
				m.vital().feel("angry")
		"tray":
			# Le plateau à plat sur la main droite, à hauteur d'épaule ; l'autre main dans le dos. Il se tient droit.
			var sway := sin(m.phase) * 0.012 * f._pace
			a.reach(true, TRAY + Vector3(-0.03, -0.06 + sway, -0.04), k, Vector3(-0.3, -1.0, 0.6))
			a.reach(false, Vector3(-0.17, 0.5, -0.05), k, Vector3(-0.3, -0.2, -1.0))
			m.body.rotation.x *= 1.0 - 0.6 * k
			m.body.rotation.z += 0.05 * k
			m.head.rotation.z += 0.04 * k
		"stir":
			# Au fourneau : il tourne la cuillère, goûte du regard, secoue la tête.
			var spin := time * 5.2
			a.reach(true, Vector3(0.42 + 0.05 * cos(spin), 0.6 + 0.01 * sin(spin * 2.0), 0.04 + 0.06 * sin(spin)), k, Vector3(-0.3, -0.2, 1.0))
			a.reach(false, Vector3(0.36, 0.55, -0.2), k, Vector3(-0.3, -0.2, -1.0))
			m.head.rotation.z -= 0.16 * k
			m.head.rotation.y += 0.12 * sin(time * 0.7) * k
		"piano":
			# Assis au clavier : les mains courent chacune de leur côté, le buste suit la musique.
			for side: float in [1.0, -1.0]:
				var run := sin(time * (1.1 if side > 0.0 else 0.8) + side)
				var hit := maxf(0.0, sin(time * (11.0 if side > 0.0 else 7.4)))
				a.reach(side > 0.0, Vector3(0.44, 0.52 - 0.025 * hit, side * 0.17 + 0.1 * run), k, Vector3(-0.5, -0.2, side))
			m.body.rotation.x += 0.07 * sin(time * 1.9) * k
			m.head.rotation.z -= (0.1 + 0.05 * sin(time * 3.8)) * k
			m.head.rotation.x += 0.08 * sin(time * 1.9) * k
		"sip":
			# Une coupe à la main ; il la porte à ses lèvres de temps en temps, et rit entre deux.
			var drink := smoothstep(0.93, 0.97, sin(time * 0.37 + m.get_instance_id() % 7))
			var laugh := smoothstep(0.75, 0.95, sin(time * 0.53 + 2.0 + m.get_instance_id() % 5))
			a.reach(true, Vector3(0.36, 0.6, 0.2).lerp(Vector3(0.38, 0.76, 0.06), drink), k, Vector3(-0.3, -0.8, 1.0))
			m.head.rotation.z += (0.16 * drink + 0.12 * laugh) * k
			m.body.rotation.z += 0.06 * laugh * k + 0.012 * laugh * sin(time * 17.0) * k
		"lever":
			# Assis à la machine : une main sur la tablette, l'autre au bras ; il l'abaisse d'un coup quand la partie part
			# (turn : 0 bras levé … 1 abaissé), et penche la tête vers les rouleaux.
			var pull := clampf(f.turn, 0.0, 1.0)
			a.reach(true, Vector3(0.34, 0.98, 0.3).lerp(Vector3(0.42, 0.52, 0.34), pull), k, Vector3(-0.3, -0.4, 1.0))
			a.reach(false, Vector3(0.34, 0.6, -0.14), k, Vector3(-0.3, -0.4, -1.0))
			m.body.rotation.z -= (0.05 + 0.12 * pull) * k
			m.body.rotation.y += 0.12 * pull * k
			m.head.rotation.z -= 0.06 * k
		"bet":
			# À la table : une main posée sur le bord, l'autre joue avec trois jetons ; il ne quitte pas le jeu des yeux.
			var roll := time * 5.0
			a.reach(false, Vector3(0.36, 0.62, -0.2), k, Vector3(-0.2, -0.5, -1.0))
			a.reach(true, Vector3(0.36 + 0.015 * sin(roll), 0.66 + 0.02 * absf(sin(roll)), 0.16).lerp(Vector3(0.5, 0.62, 0.06), clampf(f.turn, 0.0, 1.0)), k, Vector3(-0.2, -0.6, 1.0))
			m.body.rotation.z -= 0.12 * k
			m.head.rotation.z -= 0.12 * k
		"croupier":
			# Les mains à plat au bord du tapis ; de temps en temps il lisse, compte, regarde chacun.
			var wipe := smoothstep(0.7, 0.95, sin(time * 0.6 + m.get_instance_id() % 6))
			a.reach(true, Vector3(0.34, 0.6, 0.2 - 0.22 * wipe * sin(time * 3.0)), k, Vector3(-0.3, -0.4, 1.0))
			a.reach(false, Vector3(0.32, 0.6, -0.2), k, Vector3(-0.3, -0.4, -1.0))
			m.head.rotation.y += 0.3 * sin(time * 0.5 + m.get_instance_id() % 3) * k
		"deal":
			# Il sort une carte du sabot et la fait glisser (turn : 0 au sabot … 1 lâchée).
			a.reach(false, Vector3(0.3, 0.64, -0.4).lerp(Vector3(0.56, 0.62, 0.06), smoothstep(0.0, 1.0, clampf(f.turn, 0.0, 1.0))), k, Vector3(-0.3, -0.5, -1.0))
			a.reach(true, Vector3(0.32, 0.62, 0.22), k, Vector3(-0.3, -0.4, 1.0))
			m.body.rotation.y += lerpf(0.16, -0.06, clampf(f.turn, 0.0, 1.0)) * k
			m.head.rotation.z -= 0.1 * k
		"wheel":
			# Il lance le plateau : la main part de loin et accompagne (turn : 0 … 1).
			a.reach(true, Vector3(0.3, 0.72, 0.42).lerp(Vector3(0.5, 0.66, -0.04), smoothstep(0.0, 1.0, clampf(f.turn, 0.0, 1.0))), k, Vector3(-0.3, -0.4, 1.0))
			a.reach(false, Vector3(0.3, 0.6, -0.24), k, Vector3(-0.3, -0.4, -1.0))
			m.body.rotation.y += lerpf(-0.3, 0.2, clampf(f.turn, 0.0, 1.0)) * k
			m.body.rotation.z -= 0.14 * k
		"shaker":
			# Le barman : il secoue au-dessus de l'épaule, puis essuie son comptoir.
			var shake := smoothstep(0.0, 0.25, sin(time * 0.55))
			var jig := sin(time * 26.0) * 0.05
			a.reach(true, Vector3(0.36, 0.6, 0.14 + 0.16 * sin(time * 3.4)).lerp(Vector3(0.16 + jig, 1.02 + jig, 0.24), shake), k, Vector3(-0.3, -0.5, 1.0))
			a.reach(false, Vector3(0.3, 0.6, -0.2).lerp(Vector3(0.18 + jig, 1.0 + jig, 0.1), shake), k, Vector3(-0.3, -0.5, -1.0))
			m.body.rotation.x += 0.05 * sin(time * 13.0) * shake * k
			m.head.rotation.z += 0.08 * shake * k
		"slow":
			# Une danse à deux : une main tendue, l'autre dans le dos du cavalier, ils se balancent.
			var b0 := time * 2.6
			m.body.rotation.x += 0.09 * sin(b0) * k
			m.body.position.y += 0.012 * absf(sin(b0)) * k
			m.body.rotation.y += 0.08 * sin(b0 * 0.5) * k
			a.reach(true, Vector3(0.34, 0.6, 0.02), k, Vector3(-0.2, -0.3, 1.0))
			a.reach(false, Vector3(0.3, 0.78, -0.34), k, Vector3(-0.2, -0.6, -1.0))
			FigureTasks._turn(m.leg_l, 0.14 * sin(b0), k * 0.7)
			FigureTasks._turn(m.leg_r, -0.14 * sin(b0), k * 0.7)
		"groove", "groove1", "groove2", "groove3":
			# Danser sur le temps (turn : le temps de la musique, compté par la salle) : quatre façons.
			var n := f.turn
			var hit := absf(cos(n * PI))
			var sway := sin(n * PI)
			f._squat((0.07 + 0.1 * hit) * k)
			match id:
				"groove":
					# Un pas de chaque côté, les coudes au corps.
					m.body.rotation.x += 0.15 * sway * k
					m.body.rotation.y += 0.14 * sway * k
					for side: float in [1.0, -1.0]:
						a.reach(side > 0.0, Vector3(0.27, 0.72 + 0.1 * sway * side, side * 0.3), k, Vector3(-0.5, -0.5, side))
					FigureTasks._turn(m.leg_l, 0.26 * maxf(0.0, sway), k * 0.8)
					FigureTasks._turn(m.leg_r, 0.26 * maxf(0.0, -sway), k * 0.8)
				"groove1":
					# Les bras en l'air, qui ondulent.
					var w := sin(n * PI * 0.5)
					m.body.rotation.x += 0.12 * w * k
					for side: float in [1.0, -1.0]:
						a.reach(side > 0.0, Vector3(0.24, 1.08 + 0.12 * hit + 0.14 * side * w, side * 0.58 - 0.1 * w), k, Vector3(-0.3, -0.7, side))
				"groove2":
					# Le twist : épaules d'un côté, hanches de l'autre.
					m.body.rotation.y += 0.46 * sway * k
					for side: float in [1.0, -1.0]:
						a.reach(side > 0.0, Vector3(0.3, 0.68, side * 0.26 + 0.12 * sway), k, Vector3(-0.4, -0.6, side))
					FigureTasks._turn(m.shin_l, -0.3 * hit, k)
					FigureTasks._turn(m.shin_r, -0.3 * hit, k)
				"groove3":
					# Un poing qui bat la mesure, l'autre main sur la hanche.
					a.reach(true, Vector3(0.36, 0.86 + 0.3 * (1.0 - hit), 0.5), k, Vector3(-0.3, -0.7, 1.0))
					a.reach(false, Vector3(0.02, 0.62, -0.28), k, Vector3(-0.5, 0.1, -1.0))
					m.body.position.y += 0.07 * (1.0 - hit) * k
					m.head.rotation.z -= 0.16 * hit * k
			m.head.rotation.x -= 0.1 * sway * k
			if m.life:
				m.vital().feel("happy")
		"dj":
			# Une main sur la platine, l'autre au casque ou en l'air ; la tête bat la mesure.
			var n := f.turn
			var hit := absf(cos(n * PI))
			var part := fposmod(n, 32.0)
			var scratch := sin(n * TAU * 2.0) * (1.0 if fposmod(n, 8.0) > 6.0 else 0.15)
			a.reach(true, Vector3(0.42, 0.68, 0.3 + 0.07 * scratch), k, Vector3(-0.4, -0.2, 1.0))
			if part > 24.0:
				a.reach(false, Vector3(0.26, 1.08 + 0.14 * (1.0 - hit), -0.6), k, Vector3(-0.3, -0.7, -1.0))
			else:
				a.reach(false, Vector3(0.42, 0.68, -0.3 - 0.04 * sin(n)), k, Vector3(-0.4, -0.2, -1.0))
			m.body.position.y -= 0.03 * hit * k
			m.head.rotation.z -= 0.2 * hit * k
			m.body.rotation.x += 0.06 * sin(n * PI * 0.5) * k
		"count":
			# Il compte ses billets, penché : le pouce les fait glisser un à un, de temps en temps il recommence.
			var flick := fposmod(time * 3.2, 1.0)
			a.reach(true, Vector3(0.36, 0.7 - 0.05 * flick, lerpf(0.02, 0.16, flick)), k, Vector3(-0.4, -0.4, 1.0))
			a.reach(false, Vector3(0.36, 0.68, -0.06), k, Vector3(-0.4, -0.4, -1.0))
			m.body.rotation.z -= 0.12 * k
			m.head.rotation.z -= (0.22 if fposmod(time, 9.0) < 7.4 else -0.05) * k
			m.head.rotation.y += 0.05 * sin(time * 1.6) * k
		"swan":
			# Le plongeon : bras tendus au-delà de la tête, jambes serrées, le dos à peine creusé.
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.12, 1.5, side * 0.36), k, Vector3(0.0, 0.0, side))
				FigureTasks._turn(m.leg_r if side > 0.0 else m.leg_l, -0.12, k)
				FigureTasks._turn(m.shin_r if side > 0.0 else m.shin_l, -0.05, k)
			m.body.rotation = m.body.rotation.lerp(Vector3(0, 0, 0.1), k)
			m.head.rotation = m.head.rotation.lerp(Vector3(0, 0, 0.16), k)
		"haul":
			# Sous l'eau, une amphore poussée devant lui, à bout de bras.
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.2, 1.24, side * 0.3), k, Vector3(0.0, -0.3, side))
		"tuck":
			# En boule : les genoux au menton, les mains aux tibias.
			m.body.rotation = m.body.rotation.lerp(Vector3(0, 0, -0.55), k)
			m.head.rotation = m.head.rotation.lerp(Vector3(0, 0, -0.35), k)
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.36, 0.42, side * 0.2), k, Vector3(-0.3, 0.0, side))
				FigureTasks._turn(m.leg_r if side > 0.0 else m.leg_l, 1.7, k)
				FigureTasks._turn(m.shin_r if side > 0.0 else m.shin_l, -1.9, k)
		"flop":
			# Le plat : bras et jambes en étoile, qui battent l'air.
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.12 + 0.1 * sin(time * 19.0 + side), 1.02 + 0.14 * sin(time * 17.0 + side * 2.0), side * 0.56), k, Vector3(-0.2, 0.0, side))
				FigureTasks._turn(m.leg_r if side > 0.0 else m.leg_l, 0.3 * sin(time * 15.0 + side * 1.6), k)
			if m.life:
				m.vital().feel("fear")
		"paddle":
			# La pagaie double : une pale plonge d'un côté, le buste tourne, puis l'autre. La pagaie suit ses mains.
			var stroke := sin(time * 2.6)
			var dig := cos(time * 2.6)
			m.body.rotation.z -= (0.12 + 0.05 * absf(dig)) * k
			m.body.rotation.y += 0.3 * dig * signf(stroke) * absf(stroke) * k
			for side: float in [1.0, -1.0]:
				var low := maxf(0.0, stroke * side)
				a.reach(side > 0.0, Vector3(0.36 + 0.12 * dig * low, 0.72 - 0.16 * low + 0.12 * maxf(0.0, -stroke * side), side * 0.27), k, Vector3(-0.4, -0.6, side))
			m.head.rotation.y -= 0.12 * dig * k
		"cliff":
			# La paroi : une prise après l'autre, tout près du rocher ; il cherche du pied, il pousse, il souffle.
			var beat := time * 1.7
			for side: float in [1.0, -1.0]:
				var up := smoothstep(-0.6, 0.6, sin(beat + (0.0 if side > 0.0 else PI)))
				a.reach(side > 0.0, Vector3(0.3, lerpf(0.86, 1.2, up), side * lerpf(0.42, 0.34, up)), k, Vector3(-0.2, -0.6, side))
				FigureTasks._turn(m.leg_r if side > 0.0 else m.leg_l, lerpf(1.15, 0.35, up), k)
				FigureTasks._turn(m.shin_r if side > 0.0 else m.shin_l, lerpf(-1.35, -0.5, up), k)
			m.body.rotation.x += 0.1 * sin(beat) * k
			m.head.rotation.z += 0.3 * k
			m.head.rotation.y += 0.3 * sin(beat * 0.5) * k
		"abseil":
			# En rappel : assis dans le vide, les pieds contre la roche, une main haut sur la corde, l'autre à la hanche.
			a.reach(true, Vector3(0.34, 1.12, 0.06), k, Vector3(-0.2, -0.5, 1.0))
			a.reach(false, Vector3(0.02, 0.42, -0.3), k, Vector3(-0.7, 0.0, -1.0))
			m.body.rotation.z += 0.34 * k
			var spring := absf(sin(time * 1.6))
			for leg: Node3D in [m.leg_l, m.leg_r]:
				FigureTasks._turn(leg, 1.2, k)
			for shin: Node3D in [m.shin_l, m.shin_r]:
				FigureTasks._turn(shin, lerpf(-0.2, -0.8, spring), k)
			m.head.rotation.z -= 0.3 * k
		"belay":
			# Il assure : les deux mains sur la corde, la tête en l'air, un pied en avant.
			var haul := smoothstep(0.3, 0.9, sin(time * 1.7))
			a.reach(true, Vector3(0.34, lerpf(0.86, 0.6, haul), 0.06), k, Vector3(-0.4, -0.5, 1.0))
			a.reach(false, Vector3(0.24, lerpf(0.5, 0.42, haul), -0.12), k, Vector3(-0.5, -0.4, -1.0))
			m.head.rotation.z += 0.42 * k
			m.body.rotation.z += 0.08 * k
			if f._pace < 0.1:
				FigureTasks._turn(m.leg_l, 0.3, k)
				FigureTasks._turn(m.leg_r, -0.24, k)
		"sunbathe":
			# Sur le dos, les mains sous la nuque, un genou plié ; un pied bat la mesure.
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(-0.06, 1.1, side * 0.34), k, Vector3(0.0, 0.1, side))
			FigureTasks._turn(m.leg_l, 0.85, k)
			FigureTasks._turn(m.shin_l, -1.35, k)
			FigureTasks._turn(m.leg_r, 0.06 + 0.03 * sin(time * 3.4), k)
			FigureTasks._turn(m.shin_r, -0.1, k)
			m.body.position.y += 0.006 * sin(time * 1.2) * k
			m.head.rotation.y += 0.12 * sin(time * 0.4) * k
			if m.life:
				m.vital().feel("asleep")
		"netting":
			# Assis, le filet sur les genoux : la navette passe, tire le fil, repasse.
			var pull := 0.5 + 0.5 * sin(time * 2.2)
			a.reach(true, Vector3(0.36, 0.58, 0.02).lerp(Vector3(0.24, 0.86, 0.4), smoothstep(0.35, 1.0, pull)), k, Vector3(-0.4, -0.4, 1.0))
			a.reach(false, Vector3(0.36, 0.55, -0.12), k, Vector3(-0.4, -0.5, -1.0))
			m.head.rotation.z -= 0.2 * k
			m.head.rotation.y += 0.1 * sin(time * 1.1) * k
		"dance":
			var b := time * 7.4
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.18, 0.72 + 0.22 * sin(b + side), side * (0.3 + 0.06 * cos(b))), k, Vector3(-0.3, -0.4, side))
			m.body.rotation.x += 0.14 * sin(b * 0.5) * k
			m.body.rotation.y += 0.24 * sin(b * 0.5) * k
			m.body.position.y += 0.05 * absf(sin(b * 0.5)) * k
			if m.life:
				m.vital().feel("happy")
