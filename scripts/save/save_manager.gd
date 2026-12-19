class_name SaveManager
extends RefCounted
## Sauvegarde locale versionnée (un fichier JSON ; dans le navigateur, Godot le range dans IndexedDB).
## Un changement de format doit savoir relire les anciennes parties : on garde "version".

## 1 : étape 1 (une seule voiture garée). 2 : état des voitures, voitures volées puis laissées.
const VERSION := 2
const DEFAULT_PATH := "user://save.json"

var path: String


func _init(file_path := DEFAULT_PATH) -> void:
	path = file_path


## Vérifie qu'une sauvegarde lue est exploitable ; renvoie {} sinon.
static func parse(text: String) -> Dictionary:
	if text.is_empty():
		return {}
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	var data = json.data
	if not data is Dictionary:
		return {}
	var version := int(data.get("version", -1))
	if version < 1 or version > VERSION or not data.get("zone") is String:
		return {}
	var p = data.get("player")
	if not p is Dictionary or not _nums(p, ["x", "y", "facing"]):
		return {}
	if not data.get("vehicles") is Array:
		return {}
	var driving: String = data.driving if data.get("driving") is String else ""
	var vehicles: Array = []
	for v in data.vehicles:
		if not (v is Dictionary and v.get("id") is String and _nums(v, ["x", "y", "heading"])):
			continue
		# Version 1 : la Bulle a changé de place (la rue est maintenant à la circulation).
		# On ne garde sa position que si le joueur était au volant.
		if version == 1 and v.id != driving:
			continue
		var kind: String = v.kind if v.get("kind") in ["zone", "extra"] else "zone"
		vehicles.append({
			"id": v.id, "kind": kind,
			"name": v.name if v.get("name") is String else "la voiture",
			"color": v.color if v.get("color") is String and Color.html_is_valid(v.color) else "#ffd66e",
			"x": float(v.x), "y": float(v.y), "heading": float(v.heading),
			"health": clampf(float(v.health), 0.0, 100.0) if _nums(v, ["health"]) else 100.0,
		})
	return {
		"version": VERSION,
		"saved_at": float(data.get("saved_at", 0)),
		"zone": data.zone,
		"player": {"x": float(p.x), "y": float(p.y), "facing": float(p.facing)},
		"driving": driving,
		"vehicles": vehicles,
	}


static func _nums(d: Dictionary, keys: Array) -> bool:
	for k in keys:
		var v = d.get(k)
		if not (v is float or v is int) or is_nan(float(v)) or is_inf(float(v)):
			return false
	return true


func load_game() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	return parse(f.get_as_text())


## data : {zone, player: {x, y, facing}, driving, vehicles: [{id, kind, name, color, x, y, heading, health}]}
func write(data: Dictionary) -> void:
	var full := data.duplicate(true)
	full.version = VERSION
	full.saved_at = Time.get_unix_time_from_system()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return # stockage refusé : le jeu continue sans sauvegarder
	f.store_string(JSON.stringify(full))
	f.close()


func clear() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path) if path.begins_with("user://") else path)
