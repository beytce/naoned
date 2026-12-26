extends "res://tools/preview/quotidien.gd"
## Les scènes de quotidien.gd, filmées pour les bandes-annonces (voir reel.gd).


const Reel := preload("res://tools/trailer/reel.gd")


func shoot(frames: int) -> void:
	await Reel.shoot(self, frames)
