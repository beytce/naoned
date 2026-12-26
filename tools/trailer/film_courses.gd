extends "res://tools/preview/courses.gd"
## Les scènes de courses.gd, filmées pour les bandes-annonces (voir reel.gd).


const Reel := preload("res://tools/trailer/reel.gd")


func shoot(frames: int) -> void:
	await Reel.shoot(self, frames)


## Le départ du rallye et ses premiers virages, sans rejouer toute la spéciale.
func _c_rallye() -> void:
	pilot = null
	g._debug_command(["time 10.0"])
	g._debug_command(["race rally"])
	for i in 400:
		await process_frame
		if g.races.run and g.races.run.phase == "grid":
			break
	_build(p.pos2, 60.0)
	nerve = 0.55
	await film(330)
