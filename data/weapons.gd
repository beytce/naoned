## ARMES — réglages de toutes les armes, en données.
##
## kind : "melee" (corps à corps), "stun" (immobilise sans blesser), "gun" (arme à feu).
## damage : points de santé retirés (un passant en a 60, le joueur 100).
## range : portée en mètres. arc : demi-angle visé (degrés). cooldown : secondes entre deux coups.
## knock : fait tomber la cible. stun : secondes d'immobilisation.
## Armes à feu : ammo_start (munitions fournies à l'achat), ammo_pack / ammo_price (recharge en boutique),
## pellets / spread (plombs du fusil et dispersion en degrés).
## Les prix sont provisoires : ils seront équilibrés quand l'argent se gagnera (étape 5).

const ORDER := ["fists", "bat", "knife", "taser", "pistol", "shotgun"]

const WEAPONS := {
	"fists": {
		"name": "Poings", "kind": "melee", "price": 0,
		"damage": 9, "range": 1.1, "arc": 55, "cooldown": 0.45, "knock": false,
	},
	"bat": {
		"name": "Batte", "kind": "melee", "price": 40,
		"damage": 26, "range": 1.7, "arc": 60, "cooldown": 0.8, "knock": true,
		"about": "Lente, mais elle fait tomber.",
	},
	"knife": {
		"name": "Couteau", "kind": "melee", "price": 60,
		"damage": 30, "range": 1.25, "arc": 45, "cooldown": 0.5, "knock": false,
		"about": "Rapide, à bout portant.",
	},
	"taser": {
		"name": "Taser", "kind": "stun", "price": 150,
		"damage": 0, "range": 7.0, "arc": 25, "cooldown": 1.6, "stun": 4.0,
		"about": "Immobilise sans blesser.",
	},
	"pistol": {
		"name": "Pistolet", "kind": "gun", "price": 400,
		"damage": 34, "range": 22.0, "arc": 30, "cooldown": 0.35,
		"ammo_start": 24, "ammo_pack": 24, "ammo_price": 40,
		"about": "Simple, précis, bruyant.",
	},
	"shotgun": {
		"name": "Fusil à pompe", "kind": "gun", "price": 900,
		"damage": 16, "range": 9.0, "arc": 30, "cooldown": 0.95, "pellets": 6, "spread": 22, "knock": true,
		"ammo_start": 8, "ammo_pack": 8, "ammo_price": 50,
		"about": "Terrible de près, inutile de loin.",
	},
}
