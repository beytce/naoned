class_name PortKit
extends RefCounted
## Objets fixes du port de commerce (étape 21), ajoutés au décor fusionné. Les modèles viennent de
## tools/blender/port.py. Ce qui bouge (grues, navires à quai, palettes) est dans PortView.

const CURB := 0.15
## La peinture passe au-dessus des zones de couleur (PortRefit.PAINT_Y).
const LINE_Y := 0.018
const P := MeshKit.PATTERN
## Objets posés tels quels : type → modèle.
const PLAIN := {
	"port_arch": "port_arch_0", "guard_booth": "guard_booth_0", "boom_gate": "boom_gate_0", "port_office": "port_office_0",
	"logs": "logs_0", "steel_coils": "steel_coils_0", "cable_drum": "cable_drum_0", "big_bags": "big_bags_0",
	"pallet_pile": "pallet_empty", "silo": "silo_0", "big_tank": "big_tank_0", "light_mast": "light_mast_0", "ck_mast": "ck_mast_0", "truck": "truck_0",
	"big_bollard": "big_bollard_0", "rope_coil": "rope_coil_0", "quay_tyres": "quay_tyres_0", "fishing_nets": "fishing_nets_0",
	"fish_crates": "fish_crates_0", "trawler": "trawler_0", "tug": "tug_0", "buoy": "buoy_0", "dock_crates": "dock_crates_0",
}
## Ceux qui flottent : posés au niveau de l'eau.
const AFLOAT := ["trawler", "tug", "buoy"]
const CONTAINER_H := 2.6


## Ajoute l'objet p ; false si ce n'est pas un objet du port.
static func prop(kit: MeshKit, p: Dictionary, ry: float) -> bool:
	var at := Vector3(p.x, CURB, p.y)
	var color := PortRefit.tone(p.get("color", "#b8463a"))
	if PLAIN.has(p.type):
		if p.type in AFLOAT:
			at.y = 0.0
		var second := PortRefit.tone(p.get("color2", "#e6e0d0"))
		if p.type == "silo":
			color = Color(String(PortRefit.D.SILOS[posmod(roundi(p.x / 8.0), PortRefit.D.SILOS.size())]))
		elif p.type in ["guard_booth", "port_office"]:
			second = PortRefit.tone("#b8463a")
		PlantKit.place(kit, PLAIN[p.type], at, ry, Vector3.ONE, 1.0, {"paint": color, "paint2": second})
		return true
	match String(p.type):
		"container":
			var levels: Array = p.get("levels", [p.get("color", "#b8463a")])
			for k in levels.size():
				# Empilés un peu de travers, comme en vrai.
				var slip := float(absi(hash(Vector3(p.x, p.y, k))) % 100) / 100.0 - 0.5
				PlantKit.place(kit, "container_20", at + Vector3(slip * 0.16, k * CONTAINER_H, 0), ry + (PI if k % 2 else 0.0), Vector3.ONE,
					1.0 + slip * 0.12, {"paint": PortRefit.tone(levels[k])})
				PortRefit.cargo_marks(kit, at + Vector3(slip * 0.16, k * CONTAINER_H, 0), ry, PortRefit.tone(levels[k]), roundi(p.x * 3.0 + p.y * 7.0) + k, k == levels.size() - 1)
			return true
		"port_fence":
			var size: float = p.get("size", 3.0)
			var n := maxi(1, roundi(size / 3.0))
			for k in n:
				var off := Vector3((k + 0.5) * size / n - size / 2.0, 0, 0).rotated(Vector3.UP, ry)
				PlantKit.place(kit, "port_fence_0", at + off, ry, Vector3(size / n / 3.0, 1, 1), 1.0, {"paint": PortRefit.tone("#3a6a7a")})
			return true
		"crane_leg":
			return true
		"crane_rails":
			var size: float = p.get("size", 20.0)
			kit.box(p.x, CURB + LINE_Y, p.y, size, 0.02, 0.62, Color("#b98d78"), 0.0, ry)
			kit.box(p.x, CURB + 0.02, p.y, size, 0.045, 0.12, Color("#5b6064"), 0.0, ry)
			return true
		"road_line":
			var size: float = p.get("size", 10.0)
			var line := Color(String(p.get("color", "#fff1d6")))
			var n := maxi(1, floori(size / 3.0)) if p.get("dash", false) else 1
			for k in n:
				var off := Vector3((k + 0.5) * size / n - size / 2.0, 0, 0).rotated(Vector3.UP, ry)
				kit.box(p.x + off.x, CURB + LINE_Y, p.y + off.z, size / n * (0.5 if n > 1 else 1.0), 0.01, 0.14, line, 0.0, ry)
			return true
		"floor_arrow":
			var white := Color("#fff1d6")
			kit.box(p.x, CURB + LINE_Y, p.y, 2.2, 0.01, 0.24, white, 0.0, ry)
			for s: float in [-1.0, 1.0]:
				var tip := Vector3(0.78, 0, s * 0.3).rotated(Vector3.UP, ry)
				kit.box(p.x + tip.x, CURB + LINE_Y, p.y + tip.z, 1.0, 0.01, 0.24, white, 0.0, ry + s * 0.75)
			return true
		"drain":
			# Caniveau à grille de fonte.
			var size: float = p.get("size", 10.0)
			kit.box(p.x, CURB + 0.014, p.y, size, 0.01, 0.42, Color("#8a6a60"), 0.0, ry)
			var n := roundi(size / 0.5)
			for k in n:
				var off := Vector3((k + 0.5) * size / n - size / 2.0, 0, 0).rotated(Vector3.UP, ry)
				kit.box(p.x + off.x, CURB + 0.02, p.y + off.z, 0.3, 0.008, 0.3, Color("#4a3b3d"), 0.0, ry)
			return true
		"cone":
			kit.box(p.x, CURB, p.y, 0.42, 0.05, 0.42, Color("#33353a"), 0.02, ry)
			kit.cylinder(p.x, CURB + 0.05, p.y, 0.1, 0.16, 0.26, Color("#e2602c"), 12)
			kit.cylinder(p.x, CURB + 0.31, p.y, 0.07, 0.1, 0.14, Color("#f2eee4"), 12)
			kit.cylinder(p.x, CURB + 0.45, p.y, 0.03, 0.07, 0.24, Color("#e2602c"), 12)
			return true
		"jersey":
			# Muret de chantier, bandes rouges.
			kit.box(p.x, CURB, p.y, 2.9, 0.28, 0.62, Color("#c9c4b8"), 0.05, ry)
			kit.box(p.x, CURB + 0.24, p.y, 2.86, 0.6, 0.3, Color("#d6d1c5"), 0.05, ry)
			for k: float in [-1.0, 0.0, 1.0]:
				var off := Vector3(k * 0.95, 0, 0).rotated(Vector3.UP, ry)
				kit.box(p.x + off.x, CURB + 0.5, p.y + off.z, 0.42, 0.2, 0.33, Color("#c4473a"), 0.0, ry)
			return true
		"zone_marks":
			# Emplacement peint au sol : cadre et hachures jaunes.
			_marks(kit, p, ry)
			return true
	return false


static func _marks(kit: MeshKit, p: Dictionary, ry: float) -> void:
	var w: float = p.w
	var h: float = p.h
	var color := Color(String(p.get("color", "#ffcf4a")))
	var y := CURB + LINE_Y
	for s: float in [-1.0, 1.0]:
		kit.box(p.x, y, p.y + s * h / 2.0, w + 0.14, 0.012, 0.14, color, 0.0, ry)
		kit.box(p.x + s * w / 2.0, y, p.y, 0.14, 0.012, h, color, 0.0, ry)
	if p.get("hatched", false):
		var n := floori((w + h) / 1.6)
		for k in range(1, n):
			var t := k * (w + h) / n
			var a := Vector2(minf(t, w), maxf(0.0, t - w))
			var b := Vector2(maxf(0.0, t - h), minf(t, h))
			var mid := (a + b) / 2.0
			var length := a.distance_to(b)
			if length > 0.5:
				kit.box(p.x - w / 2.0 + mid.x, y - 0.002, p.y - h / 2.0 + mid.y, length, 0.012, 0.12, Color(color, 1.0), 0.0, -(b - a).angle())


## Vue de loin : les gros volumes (piles, silos, cuves) sans détail.
static func far(kit: MeshKit, p: Dictionary, ry: float) -> void:
	match String(p.type):
		"container":
			var levels: Array = p.get("levels", [])
			for k in levels.size():
				kit.box(p.x, CURB + k * CONTAINER_H, p.y, 6.06, CONTAINER_H - 0.05, 2.44, PortRefit.tone(levels[k]), 0.0, ry)
		"silo":
			kit.cylinder(p.x, 0, p.y, 3.4, 3.5, 13.0, Color("#f3e6cb"), 12)
			kit.cylinder(p.x, 13.0, p.y, 0.5, 3.6, 1.8, Color(String(PortRefit.D.SILOS[posmod(roundi(p.x / 8.0), PortRefit.D.SILOS.size())])), 12)
		"big_tank":
			kit.cylinder(p.x, 0, p.y, 5.5, 5.5, 7.2, PortRefit.tone(p.get("color", "#b8463a")).lerp(PortRefit.D.CREAM, 0.5), 14)
		"trawler", "tug", "truck":
			kit.box(p.x, 0.3, p.y, 13, 2.4, 3.6, PortRefit.tone(p.color), 0.0, ry)

