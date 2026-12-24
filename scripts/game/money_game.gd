class_name MoneyGame
extends RefCounted
## L'argent, côté joueur (étape 37) : pancartes et menu des commerces, concession, carrosserie, voitures à soi,
## amendes et fourrière, titres. Relie Economy et MyCars au jeu, comme PortGame pour le port.

const DATA := preload("res://data/economy.gd")
const CARS := preload("res://data/garage.gd")
## À portée d'une pancarte (m).
const REACH := 1.7
## Ce que la carrosserie ne prend pas.
const NOT_HERE := ["bus", "chariot", "tracteur"]
## Commandes payées en argent propre (les autres contacts paient de la main à la main).
const HONEST := ["marius", "honore", "toinette"]

var g
var eco := Economy.new()
var cars := MyCars.new()
var signs: MoneySigns
## id du commerce → son intérieur (monde).
var shops := {}
## id → où se tenir pour lire la pancarte.
var spots := {}
var bay := Rect2()
var _t := 0.0
var _stars := 0
var _told := {}
## Couleurs choisies dans les menus.
var _shade := 10


func _init(game) -> void:
	g = game
	for it: Dictionary in g.world.interiors:
		var id := String(it.def.id)
		if Economy.known(id):
			shops[id] = it
			spots[id] = MoneySigns.spot(it)
		if id == "atelier":
			var b: Dictionary = it.def.garage.bay
			bay = Rect2(b.x, b.y, b.w, b.h)
	signs = MoneySigns.new(self)
	g.add_child(signs)


# ————————————————————————— Commerces —————————————————————————

func owns(inside) -> bool:
	return inside != null and eco.has(String(inside.def.id))


## Part de recette que laisse la bande du quartier.
func share(id: String) -> float:
	var gang: String = DATA.BUSINESSES[id].get("gang", "")
	return DATA.HOSTILE_SHARE if gang != "" and gang in g.rep.hostile_gangs() else 1.0


## La pancarte sous les yeux du joueur ("" si aucune).
func sign_here() -> String:
	if g.player.vehicle or g._interior != null:
		return ""
	for id: String in spots:
		if (spots[id] as Vector2).distance_squared_to(g.player.pos2) < REACH * REACH:
			return id
	return ""


## L'action possible : [mot, texte] ; [] si rien.
func context() -> Array:
	var p: Player = g.player
	if p.vehicle:
		if bay.has_area() and bay.has_point(p.vehicle.pos2) and absf(p.vehicle.speed) < 2.0 and not (p.vehicle is Boat):
			return ["Atelier", "Réparer ou repeindre " + p.vehicle.label]
		return []
	var id := sign_here()
	if id != "":
		if not eco.has(id):
			return ["À vendre", "Acheter %s (%s)" % [DATA.BUSINESSES[id].name, euros(DATA.BUSINESSES[id].price)]]
		return ["Tes affaires", "%s · en caisse : %s" % [DATA.BUSINESSES[id].name, euros(int(eco.owned[id].till))]]
	return []


func action() -> bool:
	if context().is_empty():
		return false
	if g.player.vehicle:
		_open(_paint_page.bind(g.player.vehicle.id))
	else:
		_open(_shop_page.bind(sign_here()))
	return true


## Les marchands des nouveaux lieux. Renvoie vrai si c'est à nous de répondre.
func keeper(n: Npc) -> bool:
	match String(n.get_meta("shop", "")):
		"laundry":
			if not eco.has("laverie"):
				n.say(DATA.LINES.laverie[1], 4.0, true)
			_open(_shop_page.bind("laverie"))
		"cars":
			_open(_cars_page)
		"paint":
			_open(_paint_page.bind(""))
		_:
			return false
	return true


static func keeper_prompt(n: Npc) -> Array:
	match String(n.get_meta("shop", "")):
		"laundry": return ["Laverie", "Parler affaires avec " + n.person_name]
		"cars": return ["Concession", "Voir les voitures de " + n.person_name]
		"paint": return ["Atelier", "Réparer, repeindre, préparer une voiture"]
	return []


func _open(page: Callable) -> void:
	g.hud.set_prompt("", "")
	g.deals.open(page)
	g.get_tree().paused = true


func close() -> void:
	g.deals.close()
	g.get_tree().paused = false
	g._save()


func purse_text() -> String:
	var p: Player = g.player
	return euros(p.money) + (" propres\n%s sales" % euros(p.dirty) if p.dirty > 0 else "")


func _shop_page(id: String) -> Dictionary:
	var b: Dictionary = DATA.BUSINESSES[id]
	var p: Player = g.player
	var rows := []
	if not eco.has(id):
		rows.append({"k": "note", "text": "Recette : %s par jour.\nBlanchit : %s d'argent sale par jour (moins %d %% d'impôts).%s" % [
			euros(b.income), euros(b.wash), int(DATA.WASH_TAX * 100), "\n" + b.perk if b.perk != "" else ""]})
		var gang: String = b.get("gang", "")
		if gang != "":
			rows.append({"k": "note", "text": "Quartier des %s : s'ils te détestent, la recette tombe de moitié." % Reputation.NAMES[gang]})
		rows.append({"text": "Acheter", "sub": "Payable aussi en argent sale." if b.get("any", false) else "Le notaire ne prend que de l'argent propre.",
			"right": euros(b.price), "off": not p.can_pay(b.price, not b.get("any", false)), "why": _short(b.price, not b.get("any", false)),
			"run": func(): _buy_shop(id)})
		return {"title": b.name, "sub": "À vendre. Tu n'as pas à te presser, l'affaire t'attendra.", "money": purse_text(), "rows": rows}
	var o: Dictionary = eco.owned[id]
	var day := eco.income(id, share(id))
	if share(id) < 1.0:
		rows.append({"k": "note", "text": "Les %s te détestent : ils font fuir la moitié des clients." % Reputation.NAMES[b.gang]})
	rows.append({"k": "bar", "text": ("En caisse : %s (plus %s par jour)" % [euros(int(o.till)), euros(int(day))]) + (" · pleine, elle ne gagne plus rien" if eco.full(id, share(id)) else ""),
		"value": clampf(float(o.till) / maxf(1.0, day * DATA.TILL_DAYS), 0.0, 1.0)})
	rows.append({"key": "till", "text": "Vider la caisse", "right": "+" + euros(int(o.till)), "off": int(o.till) <= 0, "why": "La caisse est vide.", "run": func(): _collect(id)})
	rows.append({"k": "bar", "text": "À blanchir : %s sur %s (%s par jour)" % [euros(ceili(o.stock)), euros(eco.stock_cap(id)), euros(int(eco.wash(id)))],
		"value": clampf(float(o.stock) / eco.stock_cap(id), 0.0, 1.0), "color": "#c98a4a"})
	var put := mini(p.dirty, eco.stock_room(id))
	rows.append({"key": "put", "text": "Déposer l'argent sale", "sub": "Il ressort propre dans la caisse, moins %d %%." % int(DATA.WASH_TAX * 100),
		"right": euros(put), "off": put <= 0, "why": "Tu n'as pas d'argent sale sur toi." if p.dirty <= 0 else "C'est plein pour l'instant.", "run": func(): _deposit(id)})
	if int(o.stock) > 0:
		rows.append({"key": "take", "text": "Reprendre l'argent sale", "right": euros(int(o.stock)), "run": func():
			eco.withdraw(id, p)
			_done("Repris, tel quel.")})
	if id in ["perle", "coquillage"]:
		var worth := int(int(p.loot.jewels) * DATA.JEWEL_SHARE)
		rows.append({"key": "jewels", "text": "Mettre tes bijoux volés en vitrine", "sub": "%d %% de leur valeur, en argent propre." % int(DATA.JEWEL_SHARE * 100),
			"right": "+" + euros(worth), "off": worth <= 0, "why": "Pas de bijoux dans ton sac.", "run": _sell_jewels})
	var next := int(o.level) + 1
	if next < DATA.LEVELS.size():
		var cost: int = DATA.level_cost(id, next)
		rows.append({"key": "level", "text": "Travaux : %s" % String(DATA.LEVELS[next].name).to_lower(), "sub": "Recette et blanchiment × %s." % str(DATA.LEVELS[next].gain).replace(".", ","),
			"right": euros(cost), "off": not p.can_pay(cost, true), "why": _short(cost, true), "run": func():
				var why := eco.upgrade(id, p)
				_done(why if why != "" else "Les travaux sont faits. C'est tout de suite autre chose.", why == "")})
	if not o.manager:
		var cost: int = DATA.manager_cost(id)
		rows.append({"key": "manager", "text": "Engager un gérant", "sub": "Il t'envoie la recette chaque jour et garde %d %%." % int(DATA.MANAGER.cut * 100),
			"right": euros(cost), "off": not p.can_pay(cost, true), "why": _short(cost, true), "run": func():
				var why := eco.hire(id, p)
				_done(why if why != "" else "Engagé. Tu n'as plus besoin de passer.", why == "")})
	if g.police.stars > 0:
		var no := "La police te voit entrer. Sème-la d'abord." if g.police.seen else ("Ils connaissent cette cachette. Plus tard." if o.hide > 0.0 else "")
		rows.push_front({"key": "hide", "text": "Se cacher dans l'arrière-boutique", "sub": "Une heure passe, la police perd ta trace.", "off": no != "", "why": no, "run": func(): _hide(id)})
	return {"title": b.name, "sub": "À toi. %s%s%s" % [DATA.LEVELS[int(o.level)].name, ", tenu par un gérant" if o.manager else "", ". " + b.perk if b.perk != "" else "."],
		"money": purse_text(), "rows": rows}


## Il manque de l'argent : combien, et pourquoi l'argent sale ne compte pas.
func _short(price: int, clean: bool) -> String:
	var p: Player = g.player
	var miss := price - (p.money if clean else p.purse())
	if clean and p.purse() >= price:
		return "Il manque %s propres. Blanchis ton argent dans un commerce à toi." % euros(miss)
	return "Il te manque %s%s." % [euros(miss), " propres" if clean and p.dirty > 0 else ""]


func _done(text: String, bought := true) -> void:
	if bought:
		g.sound.play("buy")
	g.deals.refresh()
	g.deals.say(text)
	signs.refresh()


func _buy_shop(id: String) -> void:
	var why := eco.buy(id, g.player)
	if why != "":
		_done(why, false)
		return
	g.sound.play("buy")
	_mark()
	close()
	var b: Dictionary = DATA.BUSINESSES[id]
	g.hud.recap("C'est à toi !", [b.name, "Recette : %s par jour" % euros(b.income), "Blanchit : %s par jour" % euros(b.wash)], Color("#3e9f62"))
	Controls.rumble(0.3, 0.2, 0.3)
	var k: Npc = g.npcs.keeper_of(shops[id])
	if k:
		k.say(k.pick_line(DATA.LINES.thanks), 4.0, true)


func _collect(id: String) -> void:
	var sum := eco.collect(id, g.player)
	_done("+%s dans ta poche, propres." % euros(sum))


func _deposit(id: String) -> void:
	var sum := eco.deposit(id, g.player)
	_done("%s à la lessive. Reviens chercher le propre." % euros(sum))


func _sell_jewels() -> void:
	var p: Player = g.player
	var sum := int(int(p.loot.jewels) * DATA.JEWEL_SHARE)
	p.loot.jewels = 0
	p.money += sum
	_done("En vitrine. +%s, avec facture." % euros(sum))


func _hide(id: String) -> void:
	eco.owned[id].hide = DATA.HIDE_WAIT
	close()
	g._lie_low()


# ————————————————————————— Concession —————————————————————————

func slots() -> int:
	return int(DATA.RANKS[eco.rank].slots)


func _cars_page() -> Dictionary:
	var p: Player = g.player
	var rows := []
	for e: Array in CARS.CATALOG:
		rows.append({"key": e[0], "text": e[1], "sub": e[3], "right": euros(e[2]), "car": [e[0], CARS.COLORS[_shade][1]],
			"run": func(): g.deals.go(_car_page.bind(e[0]))})
	if not cars.list.is_empty():
		rows.append({"key": "resell", "text": "Revendre une de tes voitures", "sub": "La moitié de son prix, un peu moins si elle est cabossée.", "run": func(): g.deals.go(_resell_page)})
	return {"title": "Autos Mirador", "sub": "Argent propre seulement, on déclare tout. Dans ton garage : %d voiture%s sur %d." % [cars.list.size(), "s" if cars.list.size() > 1 else "", slots()],
		"money": purse_text(), "rows": rows, "car": [CARS.CATALOG[0][0], CARS.COLORS[_shade][1]]}


func _car_page(style: String) -> Dictionary:
	var e: Array = CARS.entry(style)
	var p: Player = g.player
	var full: bool = cars.list.size() >= slots()
	var why := "Ton garage est plein : revends une voiture, ou deviens plus riche (il s'agrandit)." if full else _short(int(e[2]), true)
	return {"title": e[1], "sub": e[3], "money": purse_text(), "back": _cars_page, "car": [style, CARS.COLORS[_shade][1]], "rows": [
		{"key": "buy", "text": "Acheter", "sub": "À toi pour toujours. Un voiturier l'apporte où tu veux.", "right": euros(e[2]), "off": full or not p.can_pay(e[2], true), "why": why,
			"run": func(): _buy_car(style)},
		_color_row(),
	]}


func _color_row() -> Dictionary:
	var names := []
	for i in CARS.COLORS.size():
		names.append([CARS.COLORS[i][0], i])
	return {"k": "pick", "key": "color", "text": "Couleur", "values": names, "index": _shade, "changed": func(i: int):
		_shade = i
		g.deals.refresh()}


func _buy_car(style: String) -> void:
	if not g.player.pay(CARS.price(style), true):
		return
	var c := cars.add(style, CARS.COLORS[_shade][1])
	g.sound.play("buy")
	close()
	# Elle attend devant la concession (celle qu'on avait dehors rentre au garage).
	bring(c)
	g.hud.recap(MyCars.name_of(c), ["Elle est à toi.", "Elle t'attend devant.", "Ensuite : téléphone, onglet Garage."], Color("#3e9f62"))
	Controls.rumble(0.3, 0.2, 0.3)


func _resell_page() -> Dictionary:
	var rows := []
	for c in cars.list:
		var ok: bool = c.state in ["garage", "out"] and vehicle_of(c) != g.player.vehicle or c.state == "garage"
		var sum: int = CARS.resale(c.style, c.health)
		rows.append({"key": c.id, "text": MyCars.name_of(c), "sub": _where(c), "right": "+" + euros(sum), "off": not ok, "car": [c.style, c.color],
			"why": "Il faut d'abord la récupérer.", "run": func():
				_put_away(c)
				cars.remove(c.id)
				g.player.money += sum
				if cars.list.is_empty():
					g.deals.go(_cars_page)
				_done("Vendue. +%s" % euros(sum))})
	return {"title": "Revendre", "sub": "", "money": purse_text(), "back": _cars_page, "rows": rows, "car": [cars.list[0].style, cars.list[0].color] if not cars.list.is_empty() else ["puce", "#ffffff"]}


# ————————————————————————— Voitures à soi —————————————————————————

func vehicle_of(c: Dictionary) -> Vehicle:
	if c.is_empty():
		return null
	for v: Vehicle in g.vehicles:
		if v.id == c.id and v.kind == "own":
			return v
	return null


## La fiche d'un véhicule ({} s'il n'est pas à nous).
func card_of(v: Vehicle) -> Dictionary:
	return cars.find(v.id) if v and v.kind == "own" else {}


static func _where(c: Dictionary) -> String:
	match String(c.state):
		"out": return "Dehors. État : %d %%" % int(c.health)
		"pound": return "À la fourrière"
		"lost": return "Détruite : l'assurance la remplace"
	return "Au garage. État : %d %%" % int(c.health)


## Rentre une voiture au garage (le véhicule disparaît de la rue).
func _put_away(c: Dictionary) -> void:
	var v := vehicle_of(c)
	if v:
		cars.follow(v)
		if v == g.player.vehicle:
			g._exit_vehicle()
		g._remove_vehicle(v)
	if c.state == "out":
		c.state = "garage"


## Fait apparaître la voiture dans la rue la plus proche. Faux si aucune rue n'est assez près.
func bring(c: Dictionary) -> bool:
	var at := _curb_near(g.player.pos2)
	if at == Vector3.INF:
		return false
	var before := cars.out()
	if not before.is_empty() and before.id != c.id:
		_put_away(before)
	var old := vehicle_of(c)
	if old:
		g._remove_vehicle(old)
	c.state = "out"
	var v: Vehicle = g._add_vehicle(MyCars.def_of(c, at))
	v.health = c.health
	cars.follow(v)
	return true


## Une place le long d'un trottoir, dans une rue proche du joueur, libre : (x, y, cap). INF si rien.
func _curb_near(p: Vector2) -> Vector3:
	var best := Vector3.INF
	var bd := 90.0
	for st: Dictionary in g.world.net.streets:
		if not StreetNet.is_road(st):
			continue
		var pts: PackedVector2Array = st.points
		for k in range(1, pts.size() - 1):
			if absf(pts[k].x - p.x) > bd + 8.0 or absf(pts[k].y - p.y) > bd + 8.0:
				continue
			var dir := (pts[k + 1] - pts[k - 1]).normalized()
			# (left_of vaut la gauche à l'écran : l'opposé est le côté où l'on roule.)
			var q := pts[k] - StreetNet.left_of(dir) * maxf(float(st.half) * 0.5, float(st.half) - 1.3)
			var d := q.distance_to(p)
			if d >= bd or d < 5.0 or g.world.blocked(q, 1.0) or g.world.interior_at(q) != null:
				continue
			if g.vehicles.any(func(v: Vehicle): return v.pos2.distance_squared_to(q) < 30.0):
				continue
			bd = d
			best = Vector3(q.x, q.y, dir.angle())
	return best


## Au téléphone : faire venir une voiture (payer la fourrière ou l'assurance si besoin).
func call_car(id: String) -> void:
	var c := cars.find(id)
	if c.is_empty():
		return
	var fee := MyCars.fee(c)
	if g.player.vehicle:
		g.hud.toast("Descends d'abord de voiture.", 2.0)
		return
	if g.police.stars > 0:
		g.hud.toast("Le voiturier ne se déplace pas avec la police dans le coin.", 2.5)
		return
	if not g.player.can_pay(fee):
		g.hud.toast("Il te manque %s." % euros(fee - g.player.purse()), 2.5)
		return
	if not bring(c):
		g.hud.toast("Aucune route par ici : rapproche-toi d'une rue.", 2.5)
		return
	g.player.pay(fee)
	g.sound.play("buy")
	g.hud.toast("%s est garée tout près (repère sur la carte)." % MyCars.name_of(c), 3.5)
	g.waypoint = Vector2(c.x, c.y)
	g._route_t = 0.0
	g._save()


# ————————————————————————— Carrosserie —————————————————————————

## La voiture sur la dalle (id : celle qu'on conduit).
func _on_bay(id: String) -> Vehicle:
	for v: Vehicle in g.vehicles:
		if (id != "" and v.id == id) or (id == "" and bay.has_point(v.pos2) and v.driver.is_empty()):
			return v
	return null


func _paint_page(id: String) -> Dictionary:
	var v := _on_bay(id)
	var page := {"title": "Carrosserie Arc-en-Ciel", "money": purse_text(), "rows": []}
	if v == null:
		page.sub = "« Gare ta voiture sur la dalle ATELIER, à côté. On la répare, on la repeint, et si elle est à toi, on la prépare. »"
		return page
	if v.two_wheels and not v.motorbike or v.style in NOT_HERE or v.kind == "rental":
		page.sub = "« Ça ? Non, désolée, je ne fais que les voitures. »"
		return page
	if v.style == "police":
		page.sub = "« Une voiture de police ? Tu veux ma mort ? Sors-moi ça d'ici. »"
		return page
	if v.wrecked:
		page.sub = "« Celle-là, c'est pour la casse. »"
		return page
	var p: Player = g.player
	var half := 0.5 if eco.has("atelier") else 1.0
	var c := card_of(v)
	page.sub = "%s · état : %d %%%s" % [v.label.substr(0, 1).to_upper() + v.label.substr(1), int(v.health), ". Tarif patron : moitié prix." if half < 1.0 else ""]
	page.car = [v.style, CARS.COLORS[_shade][1]]
	var fix := int(CARS.repair_cost(v.style, v.health) * half)
	page.rows.append({"key": "fix", "text": "Remettre à neuf", "sub": "Tôle, vitres, pneus, moteur.", "right": euros(fix) if fix > 0 else "comme neuve", "off": fix <= 0 and v.health >= 99.5 or not p.can_pay(fix),
		"why": "Elle est comme neuve." if v.health >= 99.5 else _short(fix, false), "run": func():
			if p.pay(fix):
				_remake(v, "#" + v.color.to_html(false), 100.0)
				_done("Comme neuve.")})
	page.rows.append(_color_row())
	var stars: int = g.police.stars
	var paint := int((CARS.PAINT + CARS.PAINT_STAR * stars) * half)
	var seen: bool = stars > 0 and g.police.seen
	page.rows.append({"key": "paint", "text": "Repeindre", "sub": "Nouvelles plaques aussi : la police perd ta trace." if stars > 0 else "Nouvelles plaques aussi : la police l'oublie.",
		"right": euros(paint), "off": seen or not p.can_pay(paint), "why": "La police te regarde. Sème-la d'abord." if seen else _short(paint, false), "run": func():
			if p.pay(paint):
				_remake(v, CARS.COLORS[_shade][1], v.health)
				if g.police.stars > 0:
					g.police.clear()
				_done("Elle sèche. Personne ne la reconnaîtra.")})
	if p.vehicle == v:
		# (Sur la dalle, le bouton d'action ouvre ce menu : on descend d'ici.)
		page.rows.append({"key": "out", "text": "Descendre de voiture", "run": func():
			close()
			g._exit_vehicle()})
	if c.is_empty():
		page.rows.append({"k": "note", "text": "Moteur, freins, pneus increvables et blindage : seulement sur une voiture à toi (concession Autos Mirador, à la plage)."})
		return page
	for part: String in CARS.TUNING:
		if v.motorbike and part == "armor":
			continue
		var t: Dictionary = CARS.TUNING[part]
		var level := int(c.tune.get(part, 0))
		var top: int = t.costs.size()
		var cost := int(CARS.tune_cost(c.style, part, level) * half)
		page.rows.append({"key": part, "text": t.name + (" %d / %d" % [level, top] if top > 1 else ""), "sub": t.about, "right": euros(cost) if level < top else "au maximum",
			"off": level >= top or not p.can_pay(cost), "why": "On ne peut pas faire mieux." if level >= top else _short(cost, false), "run": func():
				if p.pay(cost):
					c.tune[part] = level + 1
					v.set_tune(c.tune)
					_done("%s : monté, essayé, approuvé." % t.name)})
	return page


## La même voiture, refaite : couleur et état (le joueur reste au volant).
func _remake(v: Vehicle, color: String, health: float) -> void:
	var driving: bool = g.player.vehicle == v
	var c := card_of(v)
	if g.police.known_car == v:
		g.police.known_car = null
	var def := {"id": v.id, "name": v.label, "kind": v.kind, "color": color, "x": v.pos2.x, "y": v.pos2.y,
		"heading": rad_to_deg(v.heading), "style": v.style, "tune": v.tune}
	if driving:
		g.player.vehicle = null
		v.occupied = false
	g._remove_vehicle(v)
	var n: Vehicle = g._add_vehicle(def)
	n.health = health
	for k in ["alarm", "delivered"]:
		if v.has_meta(k):
			n.set_meta(k, v.get_meta(k))
	if not c.is_empty():
		c.color = color
		cars.follow(n)
	if driving:
		g._enter(n, false)


# ————————————————————————— Le temps, les ennuis, les titres —————————————————————————

func physics(delta: float) -> void:
	_t += delta
	if _t < 1.0:
		return
	_paid(eco.play(_t, share))
	_t = 0.0
	var c := cars.out()
	if not c.is_empty() and cars.follow(vehicle_of(c)):
		var v := vehicle_of(c)
		if v:
			v.kind = "extra"
		g.hud.toast("%s est détruite. L'assurance la remplace : %s (téléphone, onglet Garage)." % [MyCars.name_of(c), euros(CARS.fee(c.style, CARS.INSURANCE))], 5.0)
	if g.player.dirty > 0 and not _told.has("dirty") and g.police.stars == 0:
		_told.dirty = true
		if not eco.has("laverie"):
			g.hud.notify("Argent sale : la concession et le notaire n'en veulent pas. La laverie du Vieux-Carillon le blanchirait. Elle est à vendre %s." % euros(DATA.BUSINESSES.laverie.price), Color("#c98a4a"))
	var r := eco.promote(fortune())
	if r >= 0:
		var gained: int = int(DATA.RANKS[r].slots) - int(DATA.RANKS[r - 1].slots)
		g.hud.recap(DATA.RANKS[r].name, ["Ta fortune : %s" % euros(fortune())] + (["Ton garage passe à %d places" % slots()] if gained > 0 else []), Color("#d99a2c"))
		g.sound.play("buy", -6.0)
	signs.refresh()


func _paid(sum: int) -> void:
	if sum > 0:
		g.player.money += sum
		g.hud.notify("Tes gérants t'ont versé %s." % euros(sum), Color("#3e9f62"))
		g.sound.play("buy", -12.0)


## Le temps saute (sommeil, bus).
func skip(seconds: float) -> void:
	_paid(eco.skip(seconds, share))


## Tout ce qu'on possède.
func fortune() -> int:
	var sum: int = g.player.purse() + eco.worth() + cars.worth() + int(g.home.stash.get("dirty", 0))
	return sum + (int(g.home.def.price) if g.home.owned else 0)


## Au moment où la police nous attrape : on note les étoiles (elles tombent au réveil).
func note_arrest() -> void:
	_stars = g.police.stars


## Arrêté : argent sale saisi, amende, voiture à la fourrière. Renvoie les lignes du bilan.
func arrested() -> Array:
	var p: Player = g.player
	var lines := []
	var c := cars.out()
	var v := vehicle_of(c)
	if v and (v == p.vehicle or v.pos2.distance_to(p.pos2) < CARS.POUND_NEAR):
		_put_away(c)
		c.state = "pound"
		lines.append("%s à la fourrière : %s pour la récupérer (téléphone)" % [MyCars.name_of(c), euros(MyCars.fee(c))])
	if p.dirty > 0:
		lines.append("Argent sale saisi : %s" % euros(p.dirty))
		p.dirty = 0
	var fine := Economy.fine(maxi(1, _stars), p.money)
	if fine > 0:
		p.money -= fine
		lines.append("Amende : %s" % euros(fine))
	_stars = 0
	return lines


# ————————————————————————— Téléphone, carte, sauvegarde —————————————————————————

func phone_data() -> Dictionary:
	var mine := []
	var sale := []
	for id: String in DATA.BUSINESSES:
		var b: Dictionary = DATA.BUSINESSES[id]
		if eco.has(id):
			var o: Dictionary = eco.owned[id]
			mine.append({"id": id, "name": b.name, "text": "Gérant · %s par jour" % euros(int(eco.income(id, share(id)))) if o.manager else "En caisse : %s%s" % [euros(int(o.till)), " (pleine)" if eco.full(id, share(id)) else ""]})
		else:
			sale.append({"id": id, "name": b.name, "text": "À vendre %s · %s par jour" % [euros(b.price), euros(b.income)]})
	var f := fortune()
	var next: Dictionary = DATA.RANKS[mini(eco.rank + 1, DATA.RANKS.size() - 1)]
	var from := int(DATA.RANKS[eco.rank].at)
	return {"rank": DATA.RANKS[eco.rank].name, "fortune": euros(f), "next": next.name if eco.rank + 1 < DATA.RANKS.size() else "", "next_at": euros(next.at),
		"progress": 1.0 if int(next.at) <= from else clampf(float(f - from) / float(int(next.at) - from), 0.0, 1.0), "day": euros(eco.day_total()),
		"mine": mine, "sale": sale, "slots": slots(),
		"cars": cars.list.map(func(c): return {"id": c.id, "name": MyCars.name_of(c), "color": c.color, "text": _where(c), "fee": euros(MyCars.fee(c))})}


## Depuis le téléphone : poser le repère devant un commerce.
func guide(id: String) -> void:
	g.waypoint = spots[id]
	g._route_t = 0.0
	g.hud.toast("Repère posé : %s" % DATA.BUSINESSES[id].name, 2.5)


## Les commerces à soi en vert sur la carte.
func _mark() -> void:
	for pl: Dictionary in g._places:
		if eco.has(String(pl.get("id", ""))):
			pl.letter = "★"
			pl.color = Color("#9fd38a")
	signs.refresh()


func to_save() -> Dictionary:
	return {"economy": eco.to_save(), "cars": cars.to_save(), "told": _told.keys()}


func apply_save(s: Dictionary) -> void:
	eco.from_save(s.get("economy", {}))
	cars.from_save(s.get("cars", []))
	for t in s.get("told", []):
		_told[t] = true
	_mark()
	var c := cars.out()
	if not c.is_empty():
		var spot: Vector3 = g.world.free_road_spot(Vector2(c.x, c.y), c.heading)
		var v: Vehicle = g._add_vehicle(MyCars.def_of(c, spot))
		v.health = c.health


## Après le chargement : le titre d'une partie d'avant, sans fanfare.
func loaded() -> void:
	eco.promote(fortune())


static func euros(n: int) -> String:
	return Hud._euros(n)
