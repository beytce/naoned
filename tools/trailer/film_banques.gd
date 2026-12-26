extends "res://tools/preview/banques.gd"
## Les scènes de banques.gd, filmées pour les bandes-annonces (voir reel.gd).


const Reel := preload("res://tools/trailer/reel.gd")


func shoot(frames: int) -> void:
	await Reel.shoot(self, frames)


## Coffre ouvert, sac au dos : il vide les étagères.
func _s_butin() -> void:
	await _bank(Bank, 23.0, h.sites[Bank].loot[1].pos + Vector2(0, 2.4))
	h._set_door(site, "vault_door", true)
	site.cams_off = true
	p.health = 900.0
	await _settle(8)
	for k: int in [1, 0, 2]:
		if k >= site.loot.size():
			continue
		await stroll(site.loot[k].pos + Vector2(0, 0.7), 0.3, 60)
		await press("action")
		await until(func() -> bool: return h.work.is_empty(), 60)
		await shoot(12)
