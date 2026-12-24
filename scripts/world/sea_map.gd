class_name SeaMap
extends RefCounted
## Carte de l'eau, faite par tools/bake_city.gd avec la ville : pour chaque mètre, la profondeur et la
## distance au bord. L'affichage de la mer s'en sert (écume le long du rivage, eau claire puis foncée).

const FILE := "res://data/generated/sea.res"
const AREA := Rect2(-640, -260, 1680, 760)
## Valeurs hautes de l'image : profondeur (m) et distance au bord (m).
const DEEP := 3.0
const WIDE := 16.0


static func bake(z: Dictionary) -> Image:
	var t: Terrain = z.terrain
	var w := int(AREA.size.x)
	var h := int(AREA.size.y)
	var lands: Array = z.get("districts", [z])
	var depth := PackedFloat32Array()
	depth.resize(w * h)
	for j in h:
		for i in w:
			var p := AREA.position + Vector2(i + 0.5, j + 0.5)
			var d := 2.4
			for r: Dictionary in lands:
				if Rect2(r.x, r.y, r.w, r.h).has_point(p):
					d = Terrain.WATER - t.height(p)
					break
			depth[j * w + i] = d
	# L'eau limpide (relief.clear : [x, y, rayon, profondeur vue]) : on y voit le fond, si loin qu'il soit.
	for c: Array in z.get("relief", {}).get("clear", []):
		var mid := Vector2(c[0], c[1])
		var r: float = c[2]
		for j in range(maxi(0, int(mid.y - r - AREA.position.y)), mini(h, int(mid.y + r - AREA.position.y))):
			for i in range(maxi(0, int(mid.x - r - AREA.position.x)), mini(w, int(mid.x + r - AREA.position.x))):
				var k := j * w + i
				var far := (AREA.position + Vector2(i + 0.5, j + 0.5)).distance_to(mid) / r
				if depth[k] > float(c[3]):
					depth[k] = lerpf(float(c[3]), depth[k], smoothstep(0.55, 1.0, far))
	# Distance au bord : amorcée au ras de l'eau par la pente du fond, puis propagée en deux passes.
	var dist := PackedFloat32Array()
	dist.resize(w * h)
	for j in h:
		for i in w:
			var k := j * w + i
			if depth[k] <= 0.0:
				dist[k] = 0.0
				continue
			var d := WIDE
			for o: Array in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var x: int = i + o[0]
				var y: int = j + o[1]
				if x < 0 or y < 0 or x >= w or y >= h:
					continue
				var n := depth[y * w + x]
				if n <= 0.0:
					d = minf(d, depth[k] / maxf(0.001, depth[k] - n))
			dist[k] = d
	for pass_i in 2:
		var back := pass_i == 1
		for jj in h:
			var j := h - 1 - jj if back else jj
			for ii in w:
				var i := w - 1 - ii if back else ii
				var k := j * w + i
				var d := dist[k]
				if d <= 0.0:
					continue
				var s := 1 if back else -1
				if i + s >= 0 and i + s < w:
					d = minf(d, dist[k + s] + 1.0)
				if j + s >= 0 and j + s < h:
					d = minf(d, dist[k + s * w] + 1.0)
					if i > 0:
						d = minf(d, dist[k + s * w - 1] + 1.4142)
					if i < w - 1:
						d = minf(d, dist[k + s * w + 1] + 1.4142)
				dist[k] = d
	var bytes := PackedByteArray()
	bytes.resize(w * h * 2)
	for k in w * h:
		bytes[k * 2] = int(clampf(depth[k] / DEEP, 0.0, 1.0) * 255.0)
		bytes[k * 2 + 1] = int(clampf(dist[k] / WIDE, 0.0, 1.0) * 255.0)
	return Image.create_from_data(w, h, false, Image.FORMAT_RG8, bytes)


static func texture() -> Texture2D:
	return load(FILE) as Texture2D if ResourceLoader.exists(FILE) else null
